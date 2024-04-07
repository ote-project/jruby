require "jruby/dse/recorder"
require "jruby/dse/transcript_proto/expr_pb"
require "jruby/dse/transcript_proto/transcript_pb"

module Dse
  module SymbolicEquality
    class << SymbolicEquality
      def included(klass)
        super
        klass.alias_method :orig_equality, :==
        klass.define_method :== do |o|
          outcome = orig_equality o
          if symbolic? || o.symbolic?  # This check avoids recording purely-concrete conditions.
            lhs_ast, rhs_ast = as_sym_ast, o.as_sym_ast
            if !lhs_ast.nil? && !rhs_ast.nil?
              cond_expr = TranscriptProto::Expression.new(
                binary_op:
                  TranscriptProto::BinaryOp.new(
                    op: TranscriptProto::BinaryOp::Op::BIN_OP_EQ,
                    lhs: lhs_ast,
                    rhs: rhs_ast
                  )
              )
              Recorder.record_pc_atom(cond_expr, outcome: outcome)
            elsif !lhs_ast.nil? && Recorder.ignore { o.nil? } # RHS is a non-symbolic nil.
              Recorder.record_pc_atom_is_nil(lhs_ast, outcome: outcome)
            end
          end
          outcome
        end
      end
    end
  end
end
