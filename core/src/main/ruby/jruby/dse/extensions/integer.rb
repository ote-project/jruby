require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/lt"
require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class Integer
  include Dse::SymbolicEquality
  include Dse::SymbolicLessThan
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_INT]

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

  alias_method :orig_to_s, :to_s
  def to_s(base = 10)
    res = orig_to_s base
    return res unless symbolic? && base == 10

    res.with_sym_ast Dse::TranscriptProto::Expression.new(
      unary_op: Dse::TranscriptProto::UnaryOp.new(
        op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_I2S,
        expr: sym_ast
      )
    )
  end
end
