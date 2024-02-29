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
    attr_reader :sym_ast

    def with_sym_ast(ast)
      # Implementation notes: I initially wrote `with_sym_ast` to call:
      #   symbolic_copy.define_singleton_method(:sym_ast) { ast }
      # But this seemed to cause the symbolic AST to linger in the result of operations on the object (like in
      # `Time.now + 1`), because `define_singleton_method` changes the object's "metaclass" (in JRuby terms), from which
      # more objects can be created from operations.
      symbolic_copy = dup
      symbolic_copy.instance_variable_set(:@sym_ast, ast)
      symbolic_copy
    end
  end
end
