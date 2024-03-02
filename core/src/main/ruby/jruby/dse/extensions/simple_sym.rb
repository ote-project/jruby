module Dse
  # Assumes `with_sym_ast` is defined.
  module ToSymbolicVar
    def _to_symbolic_var(name, variable_type)
      with_sym_ast Dse::TranscriptProto::Expression.new(
        var: Dse::TranscriptProto::Var.new(
          name: name,
          type: variable_type
        )
      )
    end
  end
end
