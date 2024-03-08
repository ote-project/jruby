require "jruby/dse/recorder"

module Dse
  module SymbolicEquality
    class << SymbolicEquality
      def included(klass)
        super
        klass.alias_method :orig_equality, :==
        klass.define_method :== do |o|
          outcome = orig_equality o
          if symbolic? || o.symbolic?  # This check avoids recording purely-concrete conditions.
            lhs, rhs = as_sym_ast, o.as_sym_ast
            unless lhs.nil? || rhs.nil?
              cond_expr = TranscriptProto::Expression.new(
                binary_op:
                  TranscriptProto::BinaryOp.new(
                    op: TranscriptProto::BinaryOp::Op::BIN_OP_EQ,
                    lhs: lhs,
                    rhs: rhs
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