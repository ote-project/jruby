require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class Float
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_FLOAT]
end

