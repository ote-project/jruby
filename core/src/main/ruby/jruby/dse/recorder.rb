require_relative 'transcript_proto/transcript_pb'

require 'singleton'
require 'forwardable'

module Dse
  # Records symbolic execution transcript.
  class Recorder
    include TranscriptProto

    def initialize
      @elements = []  # array of TranscriptElement objects.
      @next_qid = 0
      @models = []
    end

    def model(klass, method, model_func_name)
      @models << [klass, method, model_func_name]
    end

    def start
      raise "recording already in progress" if Recorder.current.is_a? Recorder
      Recorder.set_current self
      yield
    ensure
      Recorder.clear_current
    end

    # Returns transcript in human-readable text form.
    def transcript_text
      transcript.to_s
    end

    def transcript_json
      Transcript.encode_json(transcript)
    end

    def serialize_transcript
      Transcript.encode(transcript)
    end

    # Methods for recording transcript.
    def record_pc_atom(cond, outcome:)
      pc_atom = PathConditionAtom.new(cond: cond, outcome: outcome)
      @elements << TranscriptElement.new(pc_atom: pc_atom)
    end

    def record_sql_query(query, param_values)
      qid = @next_qid
      @next_qid += 1
      param_asts = param_values.map do |v|
        ast = v.as_sym_ast
        raise NotImplementedError, "value cannot be converted to symbolic AST: #{v} (#{query})" if ast.nil?
        ast
      end
      decl = SqlQueryDecl.new(qid: qid, query: query, params: param_asts)
      @elements << TranscriptElement.new(sql_query_decl: decl)
      qid
    end

    # Returns "symbolic row" -- column values symbolically tracked whenever supported.
    #
    # Values in `col_values` must not already be symbolically tracked.
    #
    # Symbolic tracking is implemented in the recorder so that it's not performed when recording is not in progress.
    #
    # TODO(zhangwen): let caller specify which columns to track symbolically.
    def record_sql_query_result_row(qid, row_idx, col_values, col_names = nil)
      if col_names.nil?
        col_names = (0...col_values.size).map { |i| "col#{i}" }
      end

      raise ArgumentError, "#col_values (#{col_values.size}) does not match #col_names (#{col_names.size})" \
        unless col_names.size == col_values.size
      raise ArgumentError, "duplicate column names: #{col_names}" if col_names.uniq.size != col_names.size

      sym_col_values = col_names.zip(col_values).map do |col_name, v|
        raise ArgumentError, "value of column #{col_name} is already symbolically tracked: #{v}" if v.symbolic?
        v.to_symbolic_var("Q#{qid}_#{row_idx}_#{col_name}")
      end

      @elements << TranscriptElement.new(
        sql_query_res_row_decl: SqlQueryResRowDecl.new(
          qid: qid,
          columns: sym_col_values.map { |c| MaybeVar.new(var: c.sym_ast&.var) }
        )
      )
      sym_col_values
    end

    def record_sql_query_result_end(qid)
      @elements << TranscriptElement.new(
        sql_query_res_end: SqlQueryResEnd.new(qid: qid)
      )
    end

    class << self
      extend Forwardable

      def current
        Thread.current[:dse_recorder] ||= NoOpRecorder.instance
      end

      def set_current(r)
        Thread.current[:dse_recorder] = r
      end

      def clear_current
        Thread.current[:dse_recorder] = NoOpRecorder.instance
      end

      # Temporarily ignores recording transcript in a code block.
      def ignore
        old_recorder = current
        clear_current
        yield
      ensure
        set_current old_recorder
      end

      def_delegators :current,
                     :record_pc_atom, :record_sql_query, :record_sql_query_result_row, :record_sql_query_result_end
    end

    private
      def transcript
        Transcript.new(elements: @elements)
      end

      def replace_with_model(klass, method, model_func_name)
        klass.class_eval do
          alias_method "#{method}_orig", method
          define_method method do |*args|
            res = Recorder.ignore do
              send("#{method}_orig", *args)
            end

            sym_args = args.map(&:as_sym_ast)
            if sym_args.none?(&:nil?)
              # FIXME(zhangwen): maybe shouldn't mutate the original object.
              res.define_singleton_method(:sym_ast) do
                Dse::TranscriptProto::Expression.new(
                  call: Dse::TranscriptProto::Call.new(
                    function: model_func_name,
                    arguments: sym_args
                  )
                )
              end
            end
            res
          end
        end
      end
  end

  # No-op recorder, whose recording methods are all no-ops.
  class NoOpRecorder
    include Singleton

    def record_pc_atom(cond, outcome:); end
    def record_sql_query(query, params); end
    def record_sql_query_result_row(qid, row_idx, col_values, col_names = nil); col_values; end
    def record_sql_query_result_end(qid); end
  end
end
