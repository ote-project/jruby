require "jruby/dse/extensions/equality"
require "jruby/dse/transcript_proto/expr_pb"

class TrueClass
  def as_sym_ast_const
    Dse::TranscriptProto::Expression.new(
      const_boolean: Dse::TranscriptProto::ConstBoolean.new(
        value: true
      )
    )
  end
end

class FalseClass
  def as_sym_ast_const
    Dse::TranscriptProto::Expression.new(
      const_boolean: Dse::TranscriptProto::ConstBoolean.new(
        value: false
      )
    )
  end
end
