require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class TrueClass
  include Dse::SymbolicEquality
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_BOOLEAN]

  def as_sym_ast_const
    Dse::TranscriptProto::Expression.new(
      const_boolean: Dse::TranscriptProto::ConstBoolean.new(
        value: true
      )
    )
  end
end

class FalseClass
  include Dse::SymbolicEquality
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_BOOLEAN]

  def as_sym_ast_const
    Dse::TranscriptProto::Expression.new(
      const_boolean: Dse::TranscriptProto::ConstBoolean.new(
        value: false
      )
    )
  end
end
