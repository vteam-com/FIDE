part of 'magic_number_fixer.dart';

/// Names a number after where it is written, in words a constant's name
/// joins: the setting it gives (`SizedBox` `width`), the variable it
/// starts (`initial` `count`), the value it is compared with (`count`
/// `limit`).
class _ConstantNamer {
  const _ConstantNamer._();

  /// What a number compared with a value is to it.
  static const String _limit = 'limit';

  /// What a number multiplying or dividing a value is to it.
  static const String _factor = 'factor';

  /// What a number added to or taken from a value is to it.
  static const String _offset = 'offset';

  /// The word of a number no place names.
  static const String value = 'value';

  /// The operators comparing two values.
  static const Set<TokenType> _comparisons = {
    TokenType.LT,
    TokenType.LT_EQ,
    TokenType.GT,
    TokenType.GT_EQ,
    TokenType.EQ_EQ,
    TokenType.BANG_EQ,
  };

  /// The operators scaling a value.
  static const Set<TokenType> _scalings = {
    TokenType.STAR,
    TokenType.SLASH,
    TokenType.TILDE_SLASH,
    TokenType.PERCENT,
  };

  /// The words naming [number] after where it is written; empty when
  /// nothing there names it.
  static List<String> wordsOf(Expression number) {
    final parent = number.parent;
    return switch (parent) {
      NamedArgument(:final name) => [
        ..._calleeWordsOf(parent.correspondingParameter),
        name.lexeme,
      ],
      ArgumentList() => [
        ..._calleeWordsOf(number.correspondingParameter),
        ?number.correspondingParameter?.name,
      ],
      VariableDeclaration(:final name) => ['initial', name.lexeme],
      FormalParameterDefaultClause(
        parent: FormalParameter(name: final name?),
      ) =>
        ['default', name.lexeme],
      AssignmentExpression(:final leftHandSide) => [
        ?_nameOf(leftHandSide),
        value,
      ],
      BinaryExpression(:final leftOperand, :final rightOperand) =>
        switch (_nameOf(
          identical(leftOperand, number) ? rightOperand : leftOperand,
        )) {
          final name? => [name, _operandWord(parent.operator.type)],
          null => const [],
        },
      IndexExpression(:final target?) => [?_nameOf(target), 'index'],
      ReturnStatement() ||
      ExpressionFunctionBody() => [...ownerWordsOf(number), 'result'],
      _ => const [],
    };
  }

  /// The words of the declaration holding [number], telling apart two
  /// numbers written alike in different places: its function, or its
  /// class for a widget's `build`, which every widget has.
  static List<String> ownerWordsOf(AstNode number) {
    for (AstNode? node = number.parent; node != null; node = node.parent) {
      final name = switch (node) {
        MethodDeclaration(:final name)
            when name.lexeme != CodeTaxonomy.buildMethod =>
          name.lexeme,
        CompilationUnitMember() => nameOf(node),
        _ => null,
      };
      if (name != null) return [name];
    }
    return const [];
  }

  /// What a number is to the value an operator of [type] applies it to.
  static String _operandWord(TokenType type) => _comparisons.contains(type)
      ? _limit
      : _scalings.contains(type)
      ? _factor
      : _offset;

  /// The words of the function taking [parameter]: a constructor's class
  /// and name (`EdgeInsets` `all`), or a function's name.
  static List<String> _calleeWordsOf(FormalParameterElement? parameter) =>
      switch (parameter?.enclosingElement) {
        ConstructorElement(:final enclosingElement, :final name) => [
          ?enclosingElement.name,
          if (name != null && name != _unnamedConstructor) name,
        ],
        ExecutableElement(:final name?) => [name],
        _ => const [],
      };

  /// The name the element model gives an unnamed constructor.
  static const String _unnamedConstructor = 'new';

  /// The last name [expression] reads: `size` for `widget.size`; null for
  /// an expression naming nothing.
  static String? _nameOf(Expression expression) => switch (expression) {
    SimpleIdentifier(:final name) => name,
    PrefixedIdentifier(:final identifier) => identifier.name,
    PropertyAccess(:final propertyName) => propertyName.name,
    MethodInvocation(:final methodName) => methodName.name,
    IndexExpression(:final target?) => _nameOf(target),
    ParenthesizedExpression(:final expression) => _nameOf(expression),
    _ => null,
  };
}
