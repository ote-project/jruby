module Dse
  # Usage: `include Dse::ToSymbolicVar[Dse::TranscriptProto::Type::TYPE_TIMESTAMP]`
  # Assumes `with_sym_ast` is defined.
  # https://dmitryzuev.com/dev/pass-arguments-to-ruby-modules/
  class ToSymbolicVar < Module
    def self.[](variable_type)
      new(variable_type)
    end

    private
    def initialize(variable_type)
      define_method :to_symbolic_var do |name|
        with_sym_ast Dse::TranscriptProto::Expression.new(
          var: Dse::TranscriptProto::Var.new(
            name: name,
            type: variable_type
          )
        )
      end
    end
  end
end
