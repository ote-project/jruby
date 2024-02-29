require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class Time
  # I think Time objects are immutable, so no need to worry about the symbolic AST falling out of sync with the object.
  include Dse::SimpleWithSymAst
  include Dse::ToSymbolicVar
  include Dse::SymbolicEquality

  def to_symbolic_var(name)
    _to_symbolic_var name, Dse::TranscriptProto::Type::TYPE_TIMESTAMP
  end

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
end
