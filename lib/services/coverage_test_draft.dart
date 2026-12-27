import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/dart_string_literal.dart';
import 'package:fide/models/fenced_code.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/mirror_test.dart';

/// The tests a model wrote for a coverage gap, a Dart test file of their
/// own: read, checked against what a test may do, and added to the
/// project's test file by code, so the model rewrites nothing there.
class CoverageTestDraft {
  CoverageTestDraft._(this._code, this._unit, this._main);

  /// Flutter's test library.
  static const String _flutterTest = 'package:flutter_test/flutter_test.dart';

  /// Dart's own test library, which clashes with [_flutterTest].
  static const String _dartTest = 'package:test/test.dart';

  /// What `flutter test` prints after a failed test's name.
  static const String _failedMark = '[E]';

  /// The draft's text.
  final String _code;

  /// The block of its `main`.
  final Block _main;

  /// The draft, parsed.
  final CompilationUnit _unit;

  /// The tests of the model's [reply]: its first fenced block with a
  /// `main`, else the whole reply; null when neither has one.
  static CoverageTestDraft? read(String reply) {
    for (final code in [...FencedCode.blocksIn(reply), reply]) {
      final unit = parseDart(code).unit;
      if (MirrorTest.mainBlockOf(unit) case final main?) {
        return CoverageTestDraft._(code, unit, main);
      }
    }
    return null;
  }

  /// What a kept test may not do that the draft does, told to the model;
  /// null when it is fine.
  String? get problem {
    final rules = _TestRules();
    _unit.accept(rules);
    return rules.problem;
  }

  /// The statements of [main], a test file's, declaring its tests, those
  /// in groups included.
  static List<Statement> testsIn(Block main) {
    final tests = _TestCalls();
    main.accept(tests);
    return [for (final test in tests.found) test.statement];
  }

  /// The draft with its tests' names no longer starting with one of
  /// [names], the declarations tested, which the group already names.
  CoverageTestDraft withoutNames(Iterable<String> names) {
    final tests = _TestCalls();
    _main.accept(tests);
    final starts = {
      for (final name in names) ...['$name ', '${name.split('.').last} '],
    };
    final edits = <TextEdit>[];
    for (final (:name, :literal, statement: _) in tests.found) {
      final start = starts.where(name.startsWith).firstOrNull;
      if (start == null) continue;
      final short = name.substring(start.length).trim();
      if (short.isEmpty) continue;
      edits.add(
        TextEdit(
          literal.offset,
          literal.length,
          DartStringLiteral.quote(short),
        ),
      );
    }
    return edits.isEmpty ? this : read(TextEdit.applyAll(_code, edits)) ?? this;
  }

  /// The draft without its tests [log], what `flutter test` printed,
  /// tells failed, so one wrong test doesn't lose the right ones; null
  /// when none failed by name, or none is left.
  CoverageTestDraft? withoutFailed(String log) {
    final tests = _TestCalls();
    _main.accept(tests);
    final failed = [
      for (final (:name, :statement, literal: _) in tests.found)
        if (log.contains('$name $_failedMark')) statement,
    ];
    if (failed.isEmpty || failed.length == tests.found.length) return null;
    return read(
      TextEdit.applyAll(_code, [
        for (final statement in failed)
          TextEdit(statement.offset, statement.length, ''),
      ]),
    );
  }

  /// [content], the project's test file, with the draft's tests added in
  /// a group named [group], its helpers after `main` and its imports,
  /// [libraryUri]'s among them.
  String addedTo(
    String content, {
    required String group,
    required String libraryUri,
  }) {
    final body = _code.substring(
      _main.leftBracket.end,
      _main.rightBracket.offset,
    );
    final helpers = [
      for (final declaration in _unit.declarations)
        if (declaration != _main.parent?.parent?.parent)
          _code.substring(declaration.offset, declaration.end),
    ];
    var added = MirrorTest.withTests(
      content,
      '\ngroup(${DartStringLiteral.quote(group)}, () {$body});\n',
    );
    if (helpers.isNotEmpty) {
      added = '${added.trimRight()}\n\n${helpers.join('\n\n')}\n';
    }
    final wanted = {
      "import '$_flutterTest';",
      "import '$libraryUri';",
      for (final import in _unit.directives.whereType<ImportDirective>())
        if (import.uri.stringValue != _dartTest) import.toSource(),
    };
    for (final directive in wanted) {
      final present = {
        for (final import in parseDart(added).unit.directives)
          import.toSource(),
      };
      if (!present.contains(directive)) added = withDirective(added, directive);
    }
    return added;
  }
}

/// A test declared: its name, the literal giving it and its statement.
typedef _TestCall = ({String name, StringLiteral literal, Statement statement});

/// Lists the tests declared.
class _TestCalls extends RecursiveAstVisitor<void> {
  /// The tests found, in order.
  final List<_TestCall> found = [];

  @override
  void visitExpressionStatement(ExpressionStatement node) {
    if (node.expression
        case MethodInvocation(
          target: null,
          :final methodName,
          :final argumentList,
        )
        when _TestRules.testFunctions.contains(methodName.name)) {
      if (argumentList.arguments.firstOrNull case final StringLiteral literal
          when literal.stringValue != null) {
        found.add((
          name: literal.stringValue!,
          literal: literal,
          statement: node,
        ));
      }
      return;
    }
    super.visitExpressionStatement(node);
  }
}

/// Finds what makes a test unfit to keep: one that checks nothing, waits
/// on another process or a loop, or leaves files behind. The AI once
/// closed a one-line gap with a second process attacking the temporary
/// folder, which leaked folders and passed only by luck.
class _TestRules extends RecursiveAstVisitor<void> {
  /// The functions declaring a test.
  static const Set<String> testFunctions = {'test', 'testWidgets'};

  /// How the names of the functions checking something start.
  static const List<String> _checks = ['expect', 'verify', 'fail'];

  /// The class starting processes.
  static const String _processClass = 'Process';

  /// The functions blocking or ending the test run.
  static const Set<String> _blockingFunctions = {'sleep', 'exit'};

  /// How the names of the methods making a temporary folder start.
  static const String _createTemp = 'createTemp';

  /// How the names of the methods deleting a file or folder start.
  static const String _delete = 'delete';

  /// The argument leaving a test out.
  static const String _skip = 'skip';

  bool _deletes = false;

  bool _makesFolder = false;

  bool _hasTest = false;

  String? _found;

  /// The first rule broken, told to the model; null when none is.
  String? get problem =>
      _found ??
      (!_hasTest
          ? AiStrings.aiTestHasNoTest
          : _makesFolder && !_deletes
          ? AiStrings.aiTestLeavesFiles
          : null);

  @override
  void visitDoStatement(DoStatement node) => _found ??= AiStrings.aiTestLoops;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    final target = node.target;
    if (target is SimpleIdentifier && target.name == _processClass) {
      _found ??= AiStrings.aiTestStartsProcess;
    } else if (target == null && _blockingFunctions.contains(name)) {
      _found ??= AiStrings.aiTestLoops;
    } else if (target == null && testFunctions.contains(name)) {
      _hasTest = true;
      if (namedArgument(node.argumentList, _skip) != null) {
        _found ??= AiStrings.aiTestSkips;
      }
      final checks = identifierTokens(node)
          .any((token) => _checks.any(token.lexeme.startsWith));
      if (!checks) _found ??= AiStrings.aiTestChecksNothing;
    }
    _makesFolder |= name.startsWith(_createTemp);
    _deletes |= name.startsWith(_delete);
    super.visitMethodInvocation(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) =>
      _found ??= AiStrings.aiTestLoops;
}
