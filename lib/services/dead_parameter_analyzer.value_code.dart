part of 'dead_parameter_analyzer.dart';

/// What a constant is, as the [_UseInliner] folds it: `true` and `false`
/// fold the conditions reading them, `null` the null checks.
enum _ValueShape { isTrue, isFalse, isNull, other }

/// A constant as the library of the function it is passed to writes it,
/// wherever the function reads it: with `const` and the type arguments
/// its call site inferred, a dot shorthand with its type, and the library
/// to import when the function's file doesn't see a name it uses.
class _ValueCode {
  _ValueCode._(
    this.code, {
    this.importUri,
    this.noFix,
    this.shape = _ValueShape.other,
    this.isPrimary = true,
  });

  /// The `null` written for a nullable parameter with no default.
  _ValueCode.nullValue() : this._('null', shape: _ValueShape.isNull);

  /// How the function's library writes it.
  final String code;

  /// The library the function's file must import for [code] to resolve;
  /// null when it sees every name already.
  final String? importUri;

  /// Whether [code] binds as tightly as a postfix expression, so it can
  /// stand where an operand is read without parentheses.
  final bool isPrimary;

  /// Why the function's library can't write it; null when it can.
  final String? noFix;

  /// What it is, for folding.
  final _ValueShape shape;

  /// How the library [target] writes [expression], read from [content],
  /// the code of its file; [isDefault] for a parameter's default value,
  /// whose names its function sees, its class's members included.
  static _ValueCode of(
    Expression expression,
    String content,
    LibraryFragment target, {
    bool isDefault = false,
  }) {
    final shape = switch (expression) {
      BooleanLiteral(:final value) =>
        value ? _ValueShape.isTrue : _ValueShape.isFalse,
      NullLiteral() => _ValueShape.isNull,
      _ => _ValueShape.other,
    };
    final names = _NameCheck(target, isDefault: isDefault);
    expression.accept(names);
    if (names.noFix case final reason?) return _refused(reason);
    final insertions = <TextEdit>[];
    final start = expression.offset;
    switch (expression) {
      case _ when _isShorthand(expression):
        final type = expression.staticType?.element;
        if (type == null || !names.sees(type)) {
          return _refused('its value is a dot shorthand');
        }
        insertions.add(TextEdit.insert(0, type.name!));
      case final TypedLiteral literal:
        final keyword = literal.constKeyword == null ? 'const ' : '';
        final arguments = literal.typeArguments == null
            ? _typeArguments(literal.staticType, names)
            : '';
        if (arguments == null) return _refused('its type is not in scope');
        final bracket = _bracketOffset(literal) - start;
        insertions.addAll(
          bracket == 0
              ? [TextEdit.insert(0, '$keyword$arguments')]
              : [
                  TextEdit.insert(0, keyword),
                  TextEdit.insert(bracket, arguments),
                ],
        );
      case InstanceCreationExpression(keyword: null):
        insertions.add(const TextEdit.insert(0, 'const '));
      case IntegerLiteral(:final value?)
          when expression.staticType?.isDartCoreDouble ?? false:
        return _ValueCode._('${value.toDouble()}', importUri: names.importUri);
      default:
        break;
    }
    if (names.shorthands > (_isShorthand(expression) ? 1 : 0)) {
      return _refused('its value holds a dot shorthand');
    }
    return _ValueCode._(
      TextEdit.applyAll(content.substring(start, expression.end), insertions),
      importUri: names.importUri,
      shape: shape,
      isPrimary: expression.precedence >= Precedence.postfix,
    );
  }

  /// Whether [expression] is a dot shorthand, whose type its context
  /// gives.
  static bool _isShorthand(Expression expression) =>
      expression is DotShorthandPropertyAccess ||
      expression is DotShorthandInvocation ||
      expression is DotShorthandConstructorInvocation;

  /// The value code can't write, saying why.
  static _ValueCode _refused(String reason) => _ValueCode._('', noFix: reason);

  /// The offset of [literal]'s opening bracket, where type arguments go.
  static int _bracketOffset(TypedLiteral literal) => switch (literal) {
    ListLiteral(:final leftBracket) => leftBracket.offset,
    SetOrMapLiteral(:final leftBracket) => leftBracket.offset,
  };

  /// [type]'s type arguments as code writes them, `<String>`, when each
  /// is a type [names] sees; null otherwise.
  static String? _typeArguments(DartType? type, _NameCheck names) {
    if (type is! InterfaceType || type.typeArguments.isEmpty) return '';
    for (final argument in type.typeArguments) {
      final element = argument.element;
      if (element != null && !names.sees(element)) return null;
    }
    return '<${type.typeArguments.map((t) => t.getDisplayString()).join(', ')}>';
  }
}

/// Checks that the names a constant uses resolve, in the library
/// [_target] it is written into, to the same declarations: importing the
/// one library declaring those it doesn't see, refusing prefixed names,
/// names private to another file and names of several libraries.
class _NameCheck extends RecursiveAstVisitor<void> {
  _NameCheck(this._target, {required this._isDefault});

  /// How many dot shorthands the constant holds, whose type their context
  /// gives.
  int shorthands = 0;

  /// The library to import; null when none is needed.
  String? importUri;

  /// Why the constant can't be written in [_target]; null when it can.
  String? noFix;

  /// Whether the constant is a default value, whose names its function
  /// sees.
  final bool _isDefault;

  final LibraryFragment _target;

  /// Whether [element] is what its name resolves to in [_target], or its
  /// library can be imported for it.
  bool sees(Element element) {
    if (_isDefault) return true;
    final name = element.name;
    if (name == null) return false;
    final found = _target.scope.lookup(name).getter;
    if (found != null &&
        _Callable.keyOf(_declarationOf(found)) ==
            _Callable.keyOf(_declarationOf(element))) {
      return true;
    }
    final library = element.library;
    if (found != null ||
        name.startsWith('_') ||
        library == null ||
        element.enclosingElement is! LibraryElement) {
      return false;
    }
    final uri = '${library.uri}';
    if (importUri != null && importUri != uri) return false;
    importUri = uri;
    return true;
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    shorthands++;
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitDotShorthandInvocation(DotShorthandInvocation node) {
    shorthands++;
    super.visitDotShorthandInvocation(node);
  }

  @override
  void visitDotShorthandPropertyAccess(DotShorthandPropertyAccess node) {
    shorthands++;
    super.visitDotShorthandPropertyAccess(node);
  }

  @override
  void visitNamedType(NamedType node) {
    if (node.importPrefix != null) {
      noFix ??= 'its value names ${node.toSource()} through an import prefix';
    } else if (node.element case final element? when !sees(element)) {
      noFix ??= 'its value names ${node.name.lexeme}, which its file can\'t';
    }
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element != null && _isFree(node)) {
      if (element is PrefixElement) {
        noFix ??= 'its value names ${node.name} through an import prefix';
      } else if (!sees(_declarationOf(element))) {
        noFix ??= 'its value names ${node.name}, which its file can\'t';
      }
    }
    super.visitSimpleIdentifier(node);
  }

  /// The declaration [element] reads: a variable for its getter.
  static Element _declarationOf(Element element) => switch (element) {
    GetterElement(:final variable) => variable,
    _ => element,
  };

  /// Whether [node] is a name looked up in its file's scope, not a
  /// member, a label or a constructor's name read through another.
  static bool _isFree(SimpleIdentifier node) => switch (node.parent) {
    PrefixedIdentifier(:final identifier) => identifier != node,
    PropertyAccess(:final propertyName) => propertyName != node,
    MethodInvocation(:final methodName, :final target) =>
      methodName != node || target == null,
    Label() || ConstructorName() => false,
    DotShorthandPropertyAccess() ||
    DotShorthandInvocation() ||
    DotShorthandConstructorInvocation() => false,
    _ => true,
  };
}
