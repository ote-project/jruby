require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/lt"
require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class Time
  # I think Time objects are immutable, so no need to worry about the symbolic AST falling out of sync with the object.
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_TIMESTAMP]
  include Dse::SymbolicEquality
  include Dse::SymbolicLessThan

  def as_sym_ast_const
    Dse::TranscriptProto::Expression.new(
      const_timestamp: Dse::TranscriptProto::ConstTimestamp.new(
        ts_value: to_i
      )
    )
  end

  alias_method :orig_plus, :+
  def +(other)
    res = orig_plus(other)
    return res unless other.is_a?(Integer) && (symbolic? || other.symbolic?)
    res.with_sym_ast Dse::TranscriptProto::Expression.new(
      binary_op: Dse::TranscriptProto::BinaryOp.new(
        op: Dse::TranscriptProto::BinaryOp::Op::BIN_OP_TS_INCR_SEC,
        lhs: as_sym_ast,
        rhs: other.as_sym_ast
      )
    )
  end

  alias_method :orig_to_i, :to_i
  def to_i
    res = orig_to_i
    return res unless symbolic? && res.is_a?(Integer)
    res.with_sym_ast Dse::TranscriptProto::Expression.new(
      unary_op: Dse::TranscriptProto::UnaryOp.new(
        op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_TS2I,
        expr: sym_ast
      )
    )
  end

  class << self
    alias_method :orig_at, :at
    def at(*args)
      res = orig_at(*args)
      return res unless args.length == 1 && args[0].symbolic?

      res.with_sym_ast Dse::TranscriptProto::Expression.new(
        unary_op: Dse::TranscriptProto::UnaryOp.new(
          op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_I2TS,
          expr: args[0].sym_ast
        )
      )
    end
  end
end
