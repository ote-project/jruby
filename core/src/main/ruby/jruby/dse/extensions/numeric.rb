class Numeric
  # In JRuby the RubyNumeric class redefines `!` to always return false (rather than consult `isTrue`).
  # We need to track this.
  def !
    Dse::Recorder.record_pc_atom_is_truthy(sym_ast, outcome: true) if symbolic?
    false
  end
end
