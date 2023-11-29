module Dse
  INPUT_PREFIX = "DSE_IN_"

  def self.get_input_int(name)
    s = ENV["#{INPUT_PREFIX}#{name}"] || "0"
    Integer(s).to_symbolic_var(name)
  end

  def self.get_input_str(name)
    s = ENV["#{INPUT_PREFIX}#{name}"] || ""
    s.to_symbolic_var(name)
  end

  def self.write_transcript(recorder)
    File.write(ENV.fetch("DSE_OUT_PATH"), recorder.transcript_json)
  end
end
