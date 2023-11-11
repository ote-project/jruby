##
# Object extensions for symbolic tracking -- default implementations.
class Object
  def to_symbolic_var(_name)
    warn "to_symbolic_var not implemented for #{self.class.name}; returning self..."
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
    !sym_ast.nil?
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
end
