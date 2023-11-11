require "jruby/dse/extensions/equality"
require "jruby/dse/transcript_proto/expr_pb"

class Integer
  include Dse::SymbolicEquality

  def as_sym_ast_const
    if self >= -(2**63) && self <= (2**63 - 1)
      Dse::TranscriptProto::Expression.new(
        const_int64: Dse::TranscriptProto::ConstInt64.new(
          value: self
        )
      )
    else
      Dse::TranscriptProto::Expression.new(
        const_big_int: Dse::TranscriptProto::ConstBigInt.new(
          value: to_s
        )
      )
    end
  end

  def to_symbolic_var(name)
    with_sym_ast Dse::TranscriptProto::Expression.new(
      var: Dse::TranscriptProto::Var.new(
        name: name,
        type: Dse::TranscriptProto::Type::TYPE_INT
      )
    )
  end

  alias_method :orig_to_s, :to_s
  def to_s(base = 10)
    res = orig_to_s base
    return res unless symbolic? && base == 10

    ast = Dse::TranscriptProto::Expression.new(
      unary_op: Dse::TranscriptProto::UnaryOp.new(
        op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_I2S,
        expr: sym_ast
      )
    )
    res.dup.set_sym_ast ast
  end
end
