require "jruby/dse/recorder"

module Dse
  module SymbolicEquality
    alias_method :orig_equality, :==

    def ==(o)
      outcome = super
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
