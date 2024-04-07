require "jruby/dse/recorder"
require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class String
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_STRING]
  include Dse::SymbolicEquality

  def with_sym_ast(ast)
    dup.set_sym_ast ast
  end

  def as_sym_ast_const
    return nil unless ascii_only?
    Dse::TranscriptProto::Expression.new(
      const_string: Dse::TranscriptProto::ConstString.new(
        value: self
      )
    )
  end

  def to_symbolic_var(name)
    unless ascii_only?
      warn "string contains non-ASCII; not converted to symbolic variable: #{self}"
      return self
    end
    super
  end

  alias_method :orig_to_i, :to_i
  def to_i(base = 10)
    res = orig_to_i(base)
    return res unless base == 10 && symbolic? && self.orig_equality(res.to_s)
    # The last check above ensures that to_i has successfully converted the entire string.
    # If the string does not represent a decimal number, we refrain from tracking this operation symbolically.

    res.with_sym_ast Dse::TranscriptProto::Expression.new(
      unary_op: Dse::TranscriptProto::UnaryOp.new(
        op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_S2I,
        expr: sym_ast
      )
    )
  end

  alias_method :orig_replace, :replace
  def replace(other_string)
    other_sym_ast = other_string.sym_ast
    res = orig_replace(other_string)
    res.set_sym_ast other_sym_ast
  end

  alias_method :orig_initialize, :initialize
  def initialize(string = '', **opts)
    orig_initialize(string, **opts)
    set_sym_ast string.sym_ast
  end

  def empty?
    self == ""
  end

  alias_method :orig_strip, :strip
  def strip  # In case `strip` is a no-op on this string, retain the symbolic AST (if any).
    res = orig_strip
    Dse::Recorder.ignore { self == res } ? self : res
  end
end
