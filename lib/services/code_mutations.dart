import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/models/code_mutation.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_edit.dart';

/// Finds the small changes to code its tests should notice: a test still
/// passing once `includePreviews: false` says `true` doesn't check it.
abstract final class CodeMutations {
  /// The changes to the statements of [code], a library of one file,
  /// running one of [lines], in their order; none when it has parts, as a
  /// changed copy of it would not compile.
  static List<CodeMutation> of(String code, Set<int> lines) {
    final unit = parseDart(code).unit;
    if (unit.directives.any(
      (directive) => directive is PartDirective || directive is PartOfDirective,
    )) {
      return const [];
    }
    final finder = _MutationFinder(code, unit, lines);
    unit.accept(finder);
    return finder.found..sort((a, b) => a.edit.offset - b.edit.offset);
  }
}

/// Lists the changes to the statements running some lines, but in loops,
/// which could then never end, and asserts.
class _MutationFinder extends RecursiveAstVisitor<void> {
  _MutationFinder(this._code, this._unit, this._lines);

  /// What each operator is turned into.
  static const Map<TokenType, TokenType> _reversed = {
    TokenType.EQ_EQ: TokenType.BANG_EQ,
    TokenType.BANG_EQ: TokenType.EQ_EQ,
    TokenType.LT: TokenType.GT_EQ,
    TokenType.GT_EQ: TokenType.LT,
    TokenType.GT: TokenType.LT_EQ,
    TokenType.LT_EQ: TokenType.GT,
    TokenType.AMPERSAND_AMPERSAND: TokenType.BAR_BAR,
    TokenType.BAR_BAR: TokenType.AMPERSAND_AMPERSAND,
  };

  final String _code;

  final Set<int> _lines;

  final CompilationUnit _unit;

  /// The changes found.
  final List<CodeMutation> found = [];

  /// Adds the change of [token] into [replacement], told with the code of
  /// [shown] around it, when one of the lines runs it.
  void _add(Token token, String replacement, AstNode shown) {
    final statement = shown.thisOrAncestorMatching(
      (node) =>
          node is Statement ||
          node is ExpressionFunctionBody ||
          node is ConstructorInitializer,
    );
    if (statement == null) return;
    final first = _unit.lineInfo.lineAt(statement.offset);
    final last = _unit.lineInfo.lineAt(statement.end);
    if (!_lines.any((line) => first <= line && line <= last)) return;
    found.add(
      CodeMutation(
        edit: TextEdit(token.offset, token.length, replacement),
        line: _unit.lineInfo.lineAt(token.offset),
        before: _code.substring(shown.offset, shown.end),
        after:
            _code.substring(shown.offset, token.offset) +
            replacement +
            _code.substring(token.end, shown.end),
      ),
    );
  }

  @override
  void visitAssertStatement(AssertStatement node) {}

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (_reversed[node.operator.type] case final reversed?) {
      _add(node.operator, reversed.lexeme, node);
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitBooleanLiteral(BooleanLiteral node) {
    final parent = node.parent;
    _add(
      node.literal,
      '${!node.value}',
      parent is NamedArgument ? parent as AstNode : node,
    );
  }

  @override
  void visitDoStatement(DoStatement node) {}

  @override
  void visitForStatement(ForStatement node) {}

  @override
  void visitWhileStatement(WhileStatement node) {}
}
