require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class NilClass
  include Dse::SymbolicEquality
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_NIL]

  alias_method :orig_sym_equality, :== # defined in the `Dse::SymbolicEquality` module.
  def ==(o)
    if !self.symbolic? && o.symbolic?
      o.nil?  # This will record `IS_NIL(o)` in the path condition.
    else
      orig_sym_equality o
    end
  end

  # FIXME(zhangwen): Implement as_sym_ast_const?
end
