require "jruby/dse/recorder"
require "jruby/dse/transcript_proto/expr_pb"
require "jruby/dse/transcript_proto/transcript_pb"

module Dse
  module SymbolicLessThan
    class << SymbolicLessThan
      def included(klass)
        super
        if ENV["DSE_TRACK_LT"]
          define_binary_op klass, :<, TranscriptProto::BinaryOp::Op::BIN_OP_LT
          define_binary_op klass, :>, TranscriptProto::BinaryOp::Op::BIN_OP_GT
          klass.define_method(:<=) { |o| !(self > o) }
          klass.define_method(:>=) { |o| !(self < o) }
        end
      end

      private def define_binary_op(klass, method, binary_op)
        method = method.to_sym
        orig_alias = "orig_#{method}".to_sym

        klass.alias_method orig_alias, method
        klass.define_method method do |o|
          outcome = send(orig_alias, o)
          if symbolic? || o.symbolic?  # This check avoids recording purely-concrete conditions.
            lhs_ast, rhs_ast = as_sym_ast, o.as_sym_ast
            if !lhs_ast.nil? && !rhs_ast.nil?
              cond_expr = TranscriptProto::Expression.new(
                binary_op:
                  TranscriptProto::BinaryOp.new(
                    op: binary_op,
                    lhs: lhs_ast,
                    rhs: rhs_ast
                  )
              )
              Recorder.record_pc_atom(cond_expr, outcome: outcome)
            end
          end
          outcome
        end
      end
    end
  end
end

