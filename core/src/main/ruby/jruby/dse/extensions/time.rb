require "jruby/dse/extensions/equality"
require "jruby/dse/transcript_proto/expr_pb"

class Time
  # I think Time objects are immutable, so no need to worry about the symbolic AST falling out of sync with the object.
  include Dse::SymbolicEquality

  def as_sym_ast_const
    Dse::TranscriptProto::Expression.new(
      const_timestamp: Dse::TranscriptProto::ConstTimestamp.new(
        ts_value: to_i
      )
    )
  end

  def with_sym_ast(ast)
    symbolic_copy = dup
    symbolic_copy.define_singleton_method(:sym_ast) { ast }
    symbolic_copy
  end

  def to_symbolic_var(name)
    with_sym_ast Dse::TranscriptProto::Expression.new(
      var: Dse::TranscriptProto::Var.new(
        name: name,
        type: Dse::TranscriptProto::Type::TYPE_TIMESTAMP
      )
    )
  end
end
