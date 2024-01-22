class NilClass
  # FIXME(zhangwen): Implement as_sym_ast_const?

  def to_symbolic_var(name)
    with_sym_ast Dse::TranscriptProto::Expression.new(
      var: Dse::TranscriptProto::Var.new(
        name: name,
        type: Dse::TranscriptProto::Type::TYPE_NIL
      )
    )
  end
end