require "jruby/dse/recorder"

##
# Object extensions for symbolic tracking -- default implementations.
class Object
  def to_symbolic_var(_name)
    warn "to_symbolic_var not implemented for #{self.class.name}; returning self..."
    self
  end

  def with_sym_ast(_ast)
    warn "with_sym_ast not implemented for #{self.class.name}; returning self..."
    self
  end

  ##
  # Returns symbolic AST if object is symbolically tracked, nil otherwise.
  def sym_ast
    nil
  end

  ##
  # Returns whether object is symbolically tracked.
  def symbolic?
    # Because this method is called (indirectly) from !, here we use the non-instrumented ! to avoid recursion.
    sym_ast.nil?.orig_!
  end

  ##
  # Returns sym_ast if available, or symbolic AST for this constant if supported; otherwise nil.
  def as_sym_ast
    return sym_ast unless sym_ast.nil?
    as_sym_ast_const
  end

  ##
  # Returns symbolic AST for the _constant_ represented by this object; nil if not supported.
  def as_sym_ast_const
    nil
  end

  alias_method :orig_nil?, :nil?
  def nil?
    outcome = orig_nil?
    if symbolic?
      cond_expr = Dse::TranscriptProto::Expression.new(
        unary_op:
          Dse::TranscriptProto::UnaryOp.new(
            op: Dse::TranscriptProto::UnaryOp::Op::UNARY_OP_IS_NIL,
            expr: sym_ast
          )
      )
      Dse::Recorder.record_pc_atom(cond_expr, outcome: outcome)
    end
    outcome
  end

  alias_method :orig_!, :!
  def !
    nil?  # This will record an IS_NIL predicate if this object is symbolic.
    # TODO(zhangwen): implement boolean negation.
    orig_!
  end
end
