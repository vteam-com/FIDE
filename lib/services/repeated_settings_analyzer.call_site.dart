part of 'repeated_settings_analyzer.dart';

/// Reads where a widget is built for the [_CallCollector]: the class it
/// belongs to, the slot it fills, the widgets wrapping it in a `build`'s
/// result, the helper function returning it, and whether its arguments
/// can move into another widget.
class _CallSite {
  const _CallSite._();

  /// The method returning a widget's content.
  static const String _buildMethod = 'build';

  /// The class every widget extends.
  static const String _widgetClass = 'Widget';

  /// The parameter of a `build` method.
  static const String _contextName = 'context';

  /// The argument a wrapper widget takes its content in.
  static const String _childArgument = 'child';

  /// The public top-level function returning [node] itself, a helper
  /// building that widget; null when [node] is anything else.
  static _Helper? helperOf(InstanceCreationExpression node) {
    if (node.parent is! ReturnStatement &&
        node.parent is! ExpressionFunctionBody) {
      return null;
    }
    final function = node.thisOrAncestorOfType<FunctionBody>()?.parent;
    if (function is! FunctionExpression) return null;
    final declaration = function.parent;
    if (declaration is! FunctionDeclaration ||
        declaration.parent is! CompilationUnit) {
      return null;
    }
    return _Helper.of(declaration, node);
  }

  /// Whether the slot [node] is written in takes any `Widget`, so another
  /// widget can take its place: a `child`, not a `Scaffold`'s `appBar`,
  /// which takes a `PreferredSizeWidget`; checked with [typeSystem]
  /// against the `Widget` [file] sees.
  static bool fitsWidget(
    InstanceCreationExpression node,
    TypeSystem typeSystem,
    _SourceFile file,
  ) {
    final widget = file.scope.lookup(_widgetClass).getter;
    if (widget is! InterfaceElement) return false;
    AstNode current = node;
    var parent = current.parent;
    // Through the expressions and collection elements passing it on
    while (parent is ParenthesizedExpression ||
        parent is ConditionalExpression ||
        parent is IfElement ||
        parent is ForElement ||
        (parent is BinaryExpression &&
            parent.operator.type == TokenType.QUESTION_QUESTION)) {
      current = parent!;
      parent = current.parent;
    }
    final slot = switch (parent) {
      NamedArgument(:final correspondingParameter) =>
        correspondingParameter?.type,
      ArgumentList() when current is Expression =>
        current.correspondingParameter?.type,
      ListLiteral(:final staticType) =>
        staticType is InterfaceType && staticType.typeArguments.isNotEmpty
            ? staticType.typeArguments.first
            : null,
      ReturnStatement() || ExpressionFunctionBody() => switch (node
          .thisOrAncestorOfType<FunctionBody>()
          ?.parent) {
        MethodDeclaration(:final declaredFragment) =>
          declaredFragment?.element.returnType,
        FunctionExpression(:final declaredFragment) =>
          declaredFragment?.element.returnType,
        _ => null,
      },
      VariableDeclaration(:final declaredFragment) =>
        declaredFragment?.element.type,
      _ => null,
    };
    return slot != null && typeSystem.isAssignableTo(widget.thisType, slot);
  }

  /// Whether [value] works as written in another widget's `build`: it
  /// reads no state but the `context` of a `build` method, and names no
  /// static member of its own class without the class.
  static bool isMovable(Expression value) {
    final finder = _StateFinder();
    value.accept(finder);
    return finder.found.every(
          (read) => read is SimpleIdentifier && read.name == _contextName,
        ) &&
        !_NodeLister.nodesOf(value).any(_isBareStaticMember);
  }

  /// Whether [node] names a static member of a class without the class,
  /// as code inside that class may: `defaultSize`, not `Sizes.small`.
  static bool _isBareStaticMember(AstNode node) {
    if (node is! SimpleIdentifier) return false;
    final element = node.element;
    final isStaticMember = switch (element) {
      ExecutableElement(:final isStatic) || FieldElement(:final isStatic) =>
        isStatic && element?.enclosingElement is InstanceElement,
      _ => false,
    };
    return isStaticMember && !_StateFinder.isMemberName(node);
  }

  /// The class a place in [declaration] belongs to: the widget, for a
  /// widget's `State`, which is part of it; else [declaration]'s own;
  /// null outside a class.
  static String? ownerOf(ClassDeclaration? declaration) =>
      WidgetStates.widgetOf(declaration?.declaredFragment?.element)?.name ??
      declaration?.namePart.typeName.lexeme;

  /// The field of its enclosing class [value] reads, such as `text`;
  /// null when it reads anything else.
  static String? fieldRead(Expression value) => switch (value) {
    SimpleIdentifier(
      element: PropertyAccessorElement(
        :final isStatic,
        variable: FieldElement(:final name),
      ),
    )
        when !isStatic =>
      name,
    _ => null,
  };

  /// The widgets wrapping [node] in what a `build` method returns, outer
  /// first, [node] being their `child`, such as a `Tooltip`: none when it
  /// is the result itself; null when it isn't in the result.
  static List<String>? wrappersOf(InstanceCreationExpression node) {
    AstNode current = node;
    final wrappers = <String>[];
    while (true) {
      final parent = current.parent;
      switch (parent) {
        case ReturnStatement() || ExpressionFunctionBody():
          final method = node.thisOrAncestorOfType<MethodDeclaration>();
          return method?.name.lexeme == _buildMethod ? wrappers : null;
        case NamedArgument(:final name) when name.lexeme == _childArgument:
          current = parent.parent!.parent!;
          if (current is! InstanceCreationExpression) return null;
          wrappers.insert(0, current.constructorName.type.name.lexeme);
        default:
          return null;
      }
    }
  }
}
