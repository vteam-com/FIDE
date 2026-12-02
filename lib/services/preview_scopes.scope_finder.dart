part of 'preview_scopes.dart';

/// Collects the calls building one of the classes [_names], with their
/// type arguments as written, in source order.
class _ScopeFinder extends RecursiveAstVisitor<void> {
  _ScopeFinder(this._names);

  final Set<String> _names;

  /// Each call's class name and type arguments.
  final List<(String, List<String>)> built = [];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    if (node.target == null && _names.contains(name)) {
      built.add((name, _sources(node.typeArguments)));
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type;
    final name = type.name.lexeme;
    if (type.importPrefix == null && _names.contains(name)) {
      built.add((name, _sources(type.typeArguments)));
    }
    super.visitInstanceCreationExpression(node);
  }

  static List<String> _sources(TypeArgumentList? arguments) => [
    for (final argument in arguments?.arguments ?? <TypeAnnotation>[])
      argument.toSource(),
  ];
}
