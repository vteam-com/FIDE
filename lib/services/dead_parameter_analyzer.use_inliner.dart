part of 'dead_parameter_analyzer.dart';

/// Why a function's dead parameters have no fix, thrown while planning it
/// and caught by the [_FixPlanner].
class _NoFix implements Exception {
  const _NoFix(this.reason);

  /// What the finding says instead of offering the fix.
  final String reason;
}

/// One edit of the [_UseInliner]: its [edit], and where in the file its
/// replacement was copied from, when it is code kept as written, such as
/// the branch an `if` takes: the edits inside that code then apply to its
/// copy, those inside code that goes are dropped.
class _InlineEdit {
  _InlineEdit(this.edit, {this.copiedFrom});

  /// Where the replacement's code was copied from in the file; null when
  /// it is written anew.
  final int? copiedFrom;

  /// The replacement.
  final SourceEdit edit;

  /// Whether this edit's code holds all of [other]'s.
  bool contains(_InlineEdit other) =>
      other != this &&
      edit.offset <= other.edit.offset &&
      other.edit.end <= edit.end;

  /// Whether [other], inside this edit, falls in the code it copies.
  bool copies(_InlineEdit other) {
    final from = copiedFrom;
    return from != null &&
        from <= other.edit.offset &&
        other.edit.end <= from + edit.replacement.length;
  }
}

/// Writes a parameter's value where its function reads it, in the file
/// [_content] at the project-relative [_path], folding what the value
/// decides, so no dead code is left: `true` and `false` pick the branch of
/// the conditions reading them, `null` settles its null checks and `??`.
class _UseInliner {
  _UseInliner(this._content, this._path);

  final String _content;

  final String _path;

  /// The edits writing each value of [reads] in place of its read, a read
  /// of a parameter, the edits inside code another removes dropped, those
  /// inside code another copies applied to the copy; throws a [_NoFix]
  /// when a read can't take its value.
  List<SourceEdit> inlineAll(Map<SimpleIdentifier, _ValueCode> reads) =>
      _merge([
        for (final MapEntry(key: use, :value) in reads.entries)
          ..._inline(use, value),
      ]);

  /// [edits] with each one inside another made inside it: applied to the
  /// code it copies, else dropped with the code it removes.
  static List<SourceEdit> _merge(List<_InlineEdit> edits) {
    final seen = <SourceEdit>{};
    final byLength = [
      for (final edit in edits)
        if (seen.add(edit.edit)) edit,
    ]..sort((a, b) => a.edit.length.compareTo(b.edit.length));
    for (final a in byLength) {
      if (byLength.any((b) => a.contains(b) && b.contains(a))) {
        throw const _NoFix(QualityStrings.itsChangesMeetFixThe);
      }
    }
    final outer = <_InlineEdit, _InlineEdit>{};
    for (final edit in byLength) {
      final container = byLength
          .where((other) => other.contains(edit))
          .firstOrNull;
      if (container != null) outer[edit] = container;
    }
    final merged = {for (final edit in byLength) edit: edit.edit};
    for (final container in byLength) {
      final inner = [
        for (final MapEntry(key: edit, value: owner) in outer.entries)
          if (owner == container && container.copies(edit)) edit,
      ];
      if (inner.isEmpty) continue;
      merged[container] = _withInner(container, inner, merged);
    }
    return [
      for (final edit in byLength)
        if (!outer.containsKey(edit)) merged[edit]!,
    ];
  }

  /// [container]'s edit with the edits of [inner], as [merged] made them,
  /// applied to the code it copies.
  static SourceEdit _withInner(
    _InlineEdit container,
    List<_InlineEdit> inner,
    Map<_InlineEdit, SourceEdit> merged,
  ) {
    final from = container.copiedFrom!;
    final imports = {
      ?container.edit.importUri,
      for (final edit in inner) ?merged[edit]!.importUri,
    };
    if (imports.length > 1) {
      throw const _NoFix(QualityStrings.itsValuesNeedSeveralImports);
    }
    final edit = container.edit;
    return SourceEdit(
      edit.path,
      edit.offset,
      edit.original,
      TextEdit.applyAll(edit.replacement, [
        for (final child in inner)
          TextEdit(
            child.edit.offset - from,
            child.edit.length,
            merged[child]!.replacement,
          ),
      ]),
      importUri: imports.firstOrNull,
    );
  }

  /// The edits writing [value] in place of [use], a read of the
  /// parameter; throws a [_NoFix] when the read can't take it.
  List<_InlineEdit> _inline(SimpleIdentifier use, _ValueCode value) {
    if (_isAssigned(use)) {
      throw _NoFix(QualityStrings.itsFunctionAssignsUseName(use.name));
    }
    return switch (value.shape) {
      _ValueShape.isTrue => _fold(use, value: true),
      _ValueShape.isFalse => _fold(use, value: false),
      _ValueShape.isNull => _inlineNull(use),
      _ValueShape.other => [_InlineEdit(_write(use, value))],
    };
  }

  /// The edits settling what `null`, in place of [use], decides.
  List<_InlineEdit> _inlineNull(SimpleIdentifier use) {
    final parent = use.parent;
    if (parent is BinaryExpression && parent.leftOperand == use) {
      final type = parent.operator.type;
      if (type == TokenType.QUESTION_QUESTION) {
        return [_copy(parent, parent.rightOperand)];
      }
    }
    if (parent is BinaryExpression &&
        _otherOperand(parent, use) is NullLiteral) {
      return switch (parent.operator.type) {
        TokenType.EQ_EQ => _fold(parent, value: true),
        TokenType.BANG_EQ => _fold(parent, value: false),
        _ => throw _NoFix(
          QualityStrings.codeCantSettleParent(parent.toSource()),
        ),
      };
    }
    if (parent is PropertyAccess ||
        parent is MethodInvocation ||
        parent is IndexExpression ||
        parent is PostfixExpression ||
        parent is PrefixedIdentifier ||
        parent is CascadeExpression ||
        parent is VariableDeclaration) {
      throw _NoFix(
        QualityStrings.codeCantSettleParentWithNull(parent!.toSource()),
      );
    }
    return [_InlineEdit(_replace(use, 'null'))];
  }

  /// The edits folding [expression], which evaluates to [value], into
  /// what reads it: a negation, `&&` or `||`, a conditional expression, an
  /// `if` statement or a collection's `if`.
  List<_InlineEdit> _fold(Expression expression, {required bool value}) {
    var current = expression;
    var known = value;
    for (;;) {
      final parent = current.parent;
      switch (parent) {
        case ParenthesizedExpression():
          current = parent;
        case PrefixExpression(operator: Token(type: TokenType.BANG)):
          current = parent;
          known = !known;
        case BinaryExpression(:final operator)
            when operator.type == TokenType.AMPERSAND_AMPERSAND ||
                operator.type == TokenType.BAR_BAR:
          final isAnd = operator.type == TokenType.AMPERSAND_AMPERSAND;
          if (known == isAnd) {
            return [_copy(parent, _otherOperand(parent, current))];
          }
          current = parent;
        case ConditionalExpression(:final condition) when condition == current:
          return [
            _copy(
              parent,
              known ? parent.thenExpression : parent.elseExpression,
            ),
          ];
        case IfStatement(:final expression, caseClause: null)
            when expression == current:
          return [_foldIf(parent, known)];
        case IfElement(:final expression, caseClause: null)
            when expression == current:
          return [_foldIfElement(parent, known)];
        default:
          return [_InlineEdit(_replace(current, '$known'))];
      }
    }
  }

  /// The edit replacing the `if` statement [statement], whose condition
  /// is [value], by the branch it takes: unwrapped from its braces inside
  /// a block, removed when there is none.
  _InlineEdit _foldIf(IfStatement statement, bool value) {
    final branch = value ? statement.thenStatement : statement.elseStatement;
    final inBlock = statement.parent is Block;
    switch (branch) {
      case null:
        return _InlineEdit(_replace(statement, inBlock ? '' : '{}'));
      case Block(:final leftBracket, :final rightBracket) when inBlock:
        final inside = _content.substring(leftBracket.end, rightBracket.offset);
        final code = inside.trim();
        return _InlineEdit(
          _replace(statement, code),
          copiedFrom: leftBracket.end + inside.indexOf(code),
        );
      default:
        return _copy(statement, branch);
    }
  }

  /// The edit replacing the collection's `if` [element], whose condition
  /// is [value], by the element it adds, or removing it from its list
  /// when it adds none.
  _InlineEdit _foldIfElement(IfElement element, bool value) {
    final branch = value ? element.thenElement : element.elseElement;
    if (branch != null) return _copy(element, branch);
    final (elements, close) = switch (element.parent) {
      ListLiteral(:final elements, :final rightBracket) => (
        elements,
        rightBracket,
      ),
      SetOrMapLiteral(:final elements, :final rightBracket) => (
        elements,
        rightBracket,
      ),
      _ => throw const _NoFix(QualityStrings.aCollectionIfCodeCant),
    };
    final index = elements.indexOf(element);
    final (start, end) = elements.length == 1
        ? (element.offset, close.offset)
        : index + 1 < elements.length
        ? (element.offset, elements[index + 1].offset)
        : (elements[index - 1].end, element.end);
    return _InlineEdit(
      SourceEdit(_path, start, _content.substring(start, end), ''),
    );
  }

  /// The edit writing [value] in place of [use]: in braces inside a
  /// string's `$name`, in parentheses where an operator would bind it
  /// otherwise.
  SourceEdit _write(SimpleIdentifier use, _ValueCode value) {
    final parent = use.parent;
    if (parent is InterpolationExpression && parent.rightBracket == null) {
      return _replace(parent, '\${${value.code}}', importUri: value.importUri);
    }
    final bindsTighter =
        parent is BinaryExpression ||
        parent is PrefixExpression ||
        parent is PostfixExpression ||
        parent is PropertyAccess ||
        parent is PrefixedIdentifier ||
        parent is MethodInvocation ||
        parent is IndexExpression ||
        parent is AsExpression ||
        parent is IsExpression ||
        parent is ConditionalExpression ||
        parent is CascadeExpression ||
        parent is AwaitExpression;
    return _replace(
      use,
      bindsTighter && !value.isPrimary ? '(${value.code})' : value.code,
      importUri: value.importUri,
    );
  }

  /// Whether [use] is written to, not read.
  static bool _isAssigned(SimpleIdentifier use) => switch (use.parent) {
    AssignmentExpression(:final leftHandSide) => leftHandSide == use,
    PrefixExpression(:final operator, :final operand) =>
      operand == use && operator.type.isIncrementOperator,
    PostfixExpression(:final operator, :final operand) =>
      operand == use && operator.type.isIncrementOperator,
    _ => false,
  };

  /// The operand of [binary] that is not [operand].
  static Expression _otherOperand(BinaryExpression binary, AstNode operand) =>
      binary.leftOperand == operand ? binary.rightOperand : binary.leftOperand;

  /// The edit replacing [node] by the code of [kept], one of its parts,
  /// as written.
  _InlineEdit _copy(AstNode node, AstNode kept) =>
      _InlineEdit(_replace(node, _source(kept)), copiedFrom: kept.offset);

  /// The edit replacing [node] by [code], importing [importUri] when
  /// given.
  SourceEdit _replace(AstNode node, String code, {String? importUri}) =>
      SourceEdit(_path, node.offset, _source(node), code, importUri: importUri);

  /// The code of [node], as written.
  String _source(AstNode node) => _content.substring(node.offset, node.end);
}
