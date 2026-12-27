import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/models/dart_parse.dart';

/// Finds the code of a file this computer's tests can never run, as
/// `Platform.isMacOS` and the like keep it for other systems: what a
/// condition on them rules out, what follows a branch they always leave
/// by, and the private functions only such code calls.
///
/// A test for those lines can't be written here, whoever writes it, so
/// code says so at once instead of the AI trying.
class PlatformGuards extends RecursiveAstVisitor<void> {
  PlatformGuards._(this._operatingSystem);

  /// The class of `dart:io` telling the system.
  static const String _platformClass = 'Platform';

  /// Flutter's constant telling a web build, which tests never are.
  static const String _webConstant = 'kIsWeb';

  /// The system each getter of [_platformClass] tells, as
  /// `Platform.operatingSystem` names it.
  static const Map<String, String> _systems = {
    'isAndroid': 'android',
    'isFuchsia': 'fuchsia',
    'isIOS': 'ios',
    'isLinux': 'linux',
    'isMacOS': 'macos',
    'isWindows': 'windows',
  };

  /// The system running the tests, as `Platform.operatingSystem` names it.
  final String _operatingSystem;

  /// The offsets of the code never run, each a start and an end.
  final List<(int, int)> _dead = [];

  /// The private functions and methods declared, by name.
  final Map<String, List<Declaration>> _privates = {};

  /// Where each name is used.
  final Map<String, List<int>> _uses = {};

  /// The [lines] of [unit], 1-based, a test running on [operatingSystem]
  /// can never run.
  static Set<int> unreachable(
    CompilationUnit unit,
    Iterable<int> lines, {
    required String operatingSystem,
  }) {
    final guards = PlatformGuards._(operatingSystem);
    unit.accept(guards);
    // Another file of the library may call a private function
    if (!unit.directives.any(
      (d) => d is PartDirective || d is PartOfDirective,
    )) {
      guards._addUncalled();
    }
    final ranges = [
      for (final (start, end) in guards._dead)
        (unit.lineInfo.lineAt(start), unit.lineInfo.lineAt(end)),
    ];
    return {
      for (final line in lines)
        if (ranges.any((range) => range.$1 <= line && line <= range.$2)) line,
    };
  }

  /// Adds the private functions called from code never run alone, until
  /// none is left to add.
  void _addUncalled() {
    final left = {..._privates};
    var found = true;
    while (found) {
      found = false;
      for (final MapEntry(key: name, value: nodes) in {...left}.entries) {
        final uses = _uses[name] ?? const [];
        if (uses.isEmpty || !uses.every(_isDead)) continue;
        for (final node in nodes) {
          _add(node.offset, node.end);
        }
        left.remove(name);
        found = true;
      }
    }
  }

  /// Marks the code from [start] to [end] as never run.
  void _add(int start, int end) => _dead.add((start, end));

  /// Whether the code at [offset] never runs.
  bool _isDead(int offset) =>
      _dead.any((range) => range.$1 <= offset && offset < range.$2);

  /// What [condition] always is on this system; null when it depends on
  /// more than the system.
  bool? _valueOf(Expression condition) => switch (condition) {
    ParenthesizedExpression(:final expression) => _valueOf(expression),
    PrefixExpression(:final operator, :final operand)
        when operator.lexeme == '!' =>
      switch (_valueOf(operand)) {
        null => null,
        final value => !value,
      },
    BinaryExpression(:final operator, :final leftOperand, :final rightOperand)
        when operator.lexeme == '&&' || operator.lexeme == '||' =>
      _joined(
        _valueOf(leftOperand),
        _valueOf(rightOperand),
        // `false` settles an &&, `true` an ||
        settledBy: operator.lexeme == '||',
      ),
    PrefixedIdentifier(:final prefix, :final identifier)
        when prefix.name == _platformClass =>
      switch (_systems[identifier.name]) {
        null => null,
        final system => system == _operatingSystem,
      },
    SimpleIdentifier(name: _webConstant) => false,
    _ => null,
  };

  /// What `&&` or `||` makes of [left] and [right], either of which being
  /// [settledBy] settles; null when it isn't known.
  static bool? _joined(bool? left, bool? right, {required bool settledBy}) =>
      left == settledBy || right == settledBy
      ? settledBy
      : left == null || right == null
      ? null
      : !settledBy;

  /// Whether [statement] always leaves the block it is in.
  static bool _leaves(Statement? statement) => switch (statement) {
    ReturnStatement() => true,
    ExpressionStatement(:final expression) =>
      expression is ThrowExpression || expression is RethrowExpression,
    Block(:final statements) => _leaves(statements.lastOrNull),
    _ => false,
  };

  /// Marks the one of [then] and [otherwise] that [condition] rules out;
  /// returns what it always is.
  bool? _prune(Expression condition, AstNode then, AstNode? otherwise) {
    final value = _valueOf(condition);
    final ruledOut = switch (value) {
      null => null,
      true => otherwise,
      false => then,
    };
    if (ruledOut != null) _add(ruledOut.offset, ruledOut.end);
    return value;
  }

  @override
  void visitBlock(Block node) {
    for (final (index, statement) in node.statements.indexed) {
      if (statement is! IfStatement) continue;
      final taken = switch (_valueOf(statement.expression)) {
        null => null,
        true => statement.thenStatement,
        false => statement.elseStatement,
      };
      if (_leaves(taken) && index + 1 < node.statements.length) {
        _add(node.statements[index + 1].offset, node.statements.last.end);
      }
    }
    super.visitBlock(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    _prune(node.condition, node.thenExpression, node.elseExpression);
    super.visitConditionalExpression(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _declare(node.name.lexeme, node);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitIfElement(IfElement node) {
    _prune(node.expression, node.thenElement, node.elseElement);
    super.visitIfElement(node);
  }

  @override
  void visitIfStatement(IfStatement node) {
    _prune(node.expression, node.thenStatement, node.elseStatement);
    super.visitIfStatement(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _declare(node.name.lexeme, node);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    (_uses[node.name] ??= []).add(node.offset);
    super.visitSimpleIdentifier(node);
  }

  /// Keeps [node], declaring [name], when it is private.
  void _declare(String name, Declaration node) {
    if (Identifier.isPrivateName(name)) (_privates[name] ??= []).add(node);
  }
}
