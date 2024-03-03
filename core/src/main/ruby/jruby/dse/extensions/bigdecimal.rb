require "jruby/dse/transcript_proto/expr_pb"
require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/simple_sym"

require "bigdecimal"

# Symbolic tracking supported only for integer values.
class BigDecimal
  include Dse::SymbolicEquality, Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_INT]

  def as_sym_ast_const
    unless integer?
      warn "as_sym_ast_const not implemented for non-integer BigDecimal (#{self})..."
      return nil
    end
    to_i.as_sym_ast_const
  end

  def to_symbolic_var(name)
    unless integer?
      warn "to_symbolic_var not implemented for non-integer BigDecimal (#{self}); returning self..."
      return self
    end
    super
  end

  private
  def integer?
    frac.zero?
  end
end
