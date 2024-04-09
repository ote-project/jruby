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
      @sql_ignore_regexes = []  # do not record SQL queries that match any of these regexes.
    end

    def ignore_sql_matching(pattern)
      @sql_ignore_regexes << pattern
    end

    # `filter` is a lambda that takes the same arguments as the method and returns true if the call should be modeled.
    # `filter` is evaluated without recording.
    # If `filter` is not provided, all calls are modeled.
    def model(klass, method, model_func_name, include_self: false, filter: nil)
      @models << [klass, method, model_func_name, include_self, filter]
    end

    def start
      raise "recording already in progress" if Recorder.current.is_a? Recorder
      @models.each do |klass, method, model_func_name, include_self, filter|
        replace_with_model klass, method, model_func_name, include_self, filter
      end
      Recorder.set_current self
      yield
    ensure
      Recorder.clear_current
      @models.each do |klass, method, _, _|
        restore_original_method klass, method
      end
    end

    def transcript_json
      Transcript.encode_json(transcript)
    end

    # Methods for recording transcript.
    def record_pc_atom(cond, outcome:)
      st = if Dse.do_include_stacktrace then caller.join("\n") else nil end
      pc_atom = PathConditionAtom.new(cond: cond, outcome: outcome, stacktrace: st)
      @elements << TranscriptElement.new(pc_atom: pc_atom)
    end

    def record_pc_atom_is_nil(expr_ast, outcome:) # Convenience function.
      cond_ast = Dse::TranscriptProto::Expression.new(
        unary_op:
          Dse::TranscriptProto::UnaryOp.new(
            op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_IS_NIL,
            expr: expr_ast
          )
      )
      record_pc_atom(cond_ast, outcome: outcome)
    end

    def record_pc_atom_is_truthy(expr_ast, outcome:) # Convenience function.
      cond_ast = Dse::TranscriptProto::Expression.new(
        unary_op:
          Dse::TranscriptProto::UnaryOp.new(
            op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_IS_TRUTHY,
            expr: expr_ast
          )
      )
      record_pc_atom(cond_ast, outcome: outcome)
    end

    def record_sql_query(query, param_values)
      return -1 if @sql_ignore_regexes.any? { |r| r.match?(query) }

      qid = @next_qid
      @next_qid += 1
      param_asts = param_values.map do |v|
        ast = v.as_sym_ast
        raise NotImplementedError, "value cannot be converted to symbolic AST: #{v} (#{query})" if ast.nil?
        ast
      end
      st = if Dse.do_include_stacktrace then caller.join("\n") else nil end
      decl = SqlQueryDecl.new(qid: qid, query: query, params: param_asts, stacktrace: st)
      @elements << TranscriptElement.new(sql_query_decl: decl)
      qid
    end

    # Returns "symbolic row" -- column values symbolically tracked whenever supported.
    #
    # Values in `col_values` must not already be symbolically tracked.
    #
    # Symbolic tracking is implemented in the recorder so that it's not performed when recording is not in progress.
    # Currently `col_types` is unused.
    #
    # TODO(zhangwen): let caller specify which columns to track symbolically.
    def record_sql_query_result_row(qid, row_idx, col_values, col_names = nil, col_types = nil)
      return col_values if qid == -1

      sym_col_values = col_values.map.with_index do |v, col_idx|
        raise ArgumentError, "value of column #{i} is already symbolically tracked: #{v}" if v.symbolic?
        name = "Q#{qid}_#{row_idx}_#{col_idx}"
        v.to_symbolic_var(name)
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
      return if qid == -1
      @elements << TranscriptElement.new(
        sql_query_res_end: SqlQueryResEnd.new(qid: qid)
      )
    end

    def transcript
      Transcript.new(elements: @elements)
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

      # Temporarily skips recording path-condition atoms in a code block.
      def ignore_branching
        old_recorder = current
        set_current IgnoreBranchingRecorder.new(old_recorder)
        yield
      ensure
        set_current old_recorder
      end

      def_delegators :current,
                     :record_pc_atom, :record_pc_atom_is_nil, :record_pc_atom_is_truthy,
                     :record_sql_query, :record_sql_query_result_row,
                     :record_sql_query_result_end
    end

    private
      def get_visibility(klass, method_name)
        if klass.private_method_defined?(method_name)
          :private
        elsif klass.protected_method_defined?(method_name)
          :protected
        elsif klass.public_method_defined?(method_name)
          :public
        else
          raise ArgumentError, "method #{method_name} not found in #{klass}"
        end
      end

      def set_visibility(klass, method_name, visibility)
        if [:private, :protected, :public].include?(visibility)
          klass.send(visibility, method_name)
        else
          raise ArgumentError, "invalid visibility: #{visibility}"
        end
      end

      def make_orig_method_alias(method_name)
        "#{method_name}_orig"
      end

      def replace_with_model(klass, method_name, model_func_name, include_self, filter)
        visibility = get_visibility(klass, method_name)
        orig_alias = make_orig_method_alias(method_name)
        klass.class_eval do
          # Don't use `alias_method`: In JRuby it adds a layer of indirection when the alias is called,
          # which means if we keep replacing and restoring a method, it will get slower and slower.
          define_method orig_alias, instance_method(method_name)
          private orig_alias

          define_method method_name do |*args|
            if !filter.nil? && Recorder.ignore { !filter.call(*args) }
              return send(orig_alias, *args)
            end

            res = Recorder.ignore do
              send(orig_alias, *args)
            end

            all_args = args.dup
            all_args.unshift self if include_self
            return res if all_args.none?(&:symbolic?)

            all_sym_args = all_args.map(&:as_sym_ast)
            return res if all_sym_args.any?(&:nil?) # Some arguments cannot be converted to symbolic AST.

            res.with_sym_ast(
              Dse::TranscriptProto::Expression.new(
                call: Dse::TranscriptProto::Call.new(
                  function: model_func_name,
                  arguments: all_sym_args
                )
              )
            )
          end
        end
        set_visibility(klass, method_name, visibility)
      end

    def restore_original_method(klass, method_name)
      visibility = get_visibility(klass, method_name)
      orig_alias = make_orig_method_alias(method_name)
      klass.class_eval do
        define_method method_name, instance_method(orig_alias)
        undef_method orig_alias
      end
      set_visibility(klass, method_name, visibility)
    end
  end

  # No-op recorder, whose recording methods are all no-ops.
  class NoOpRecorder
    include Singleton

    def record_pc_atom(cond, outcome:); end
    def record_pc_atom_is_nil(expr_ast, outcome:); end
    def record_pc_atom_is_truthy(expr_ast, outcome:); end
    def record_sql_query(query, params); -1; end
    def record_sql_query_result_row(qid, row_idx, col_values, col_names = nil, col_types = nil); col_values; end
    def record_sql_query_result_end(qid); end
  end

  class IgnoreBranchingRecorder
    extend Forwardable

    def initialize(recorder)
      @recorder = recorder
    end

    def record_pc_atom(cond, outcome:); end
    def record_pc_atom_is_nil(expr_ast, outcome:); end
    def record_pc_atom_is_truthy(expr_ast, outcome:); end

    def_delegators :@recorder,
                   :record_sql_query, :record_sql_query_result_row,
                   :record_sql_query_result_end
  end
end
