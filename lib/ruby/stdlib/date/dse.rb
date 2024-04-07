require "jruby/dse/extensions/equality"
require "jruby/dse/extensions/lt"

class Time
  alias_method :orig_to_datetime, :to_datetime
  def to_datetime
    res = orig_to_datetime
    return res unless symbolic?
    res.with_sym_ast sym_ast
  end
end

class DateTime
  include Dse::SymbolicEquality
  include Dse::SymbolicLessThan

  def self.now
    Time.now.to_datetime
  end
end

