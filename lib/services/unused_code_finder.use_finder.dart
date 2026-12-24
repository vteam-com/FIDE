part of 'unused_code_finder.dart';

/// Finds where a variable or field nothing reads is still named: the
/// writes setting it, the constructor initializers and the `this.`
/// parameters filling it.
class _UseFinder extends RecursiveAstVisitor<void> {
  _UseFinder(this._element);

  /// The variable or field looked for.
  final Element _element;

  /// The nodes naming it, in the order written.
  final List<AstNode> uses = [];

  /// The nodes under [node] naming [element].
  static List<AstNode> of(AstNode node, Element element) {
    final finder = _UseFinder(element);
    node.accept(finder);
    return finder.uses;
  }

  @override
  void visitConstructorFieldInitializer(ConstructorFieldInitializer node) {
    if (_isOf(node.fieldName.element)) {
      uses.add(node);
      // Its field's name is this use, not another
      node.expression.accept(this);
      return;
    }
    super.visitConstructorFieldInitializer(node);
  }

  @override
  void visitFieldFormalParameter(FieldFormalParameter node) {
    if (node.declaredFragment?.element
        case FieldFormalParameterElement(:final field) when _isOf(field)) {
      uses.add(node);
    }
    super.visitFieldFormalParameter(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (_isOf(NameLocator.referencedBy(node))) uses.add(node);
  }

  /// Whether [element] is the one looked for, or its getter or setter.
  bool _isOf(Element? element) => switch (element?.baseElement) {
    PropertyAccessorElement(:final variable) =>
      variable.baseElement == _element,
    final other => other != null && other == _element,
  };
}
