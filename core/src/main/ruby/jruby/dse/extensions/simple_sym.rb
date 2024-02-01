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

  # Assumes class instances are immutable and can be duplicated.
  module SimpleWithSymAst
    def with_sym_ast(ast)
      symbolic_copy = dup
      symbolic_copy.define_singleton_method(:sym_ast) { ast }
      symbolic_copy
    end
  end
end