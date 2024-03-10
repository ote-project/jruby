require "date"

require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/simple_sym"
require "jruby/dse/transcript_proto/expr_pb"

class Date
  include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_DATE]
  include Dse::SymbolicEquality

  UNIX_EPOCH = Date.new(1970, 1, 1)

  def as_sym_ast_const
    days_since_epoch = compute_days_since_epoch
    if days_since_epoch.nil?
      nil
    else
      Dse::TranscriptProto::Expression.new(
        const_date: Dse::TranscriptProto::ConstDate.new(
          days_since_epoch: days_since_epoch
        )
      )
    end
  end

  def with_sym_ast(ast)
    dup.set_sym_ast ast
  end

  private
    # Returns days since UNIX epoch (integer), or nil if conversion didn't work
    def compute_days_since_epoch
      delta = (self - UNIX_EPOCH).to_i
      if UNIX_EPOCH + delta == self then delta else nil end
    end
end
