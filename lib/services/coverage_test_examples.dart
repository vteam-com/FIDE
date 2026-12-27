import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/coverage_test_draft.dart';
import 'package:fide/services/mirror_test.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';

/// Finds the project's tests showing the model how to build and check what
/// a coverage gap's code uses.
abstract final class CoverageTestExamples {
  /// The tests of the project at [projectPath] using the most of [used],
  /// the project's names the gap's code uses, and of the arguments the
  /// declarations of [unit] at [lines] give; none when [testContent], that
  /// of [testPath], has tests: they show it already, and a longer request
  /// is slower.
  static String of(
    String projectPath, {
    required String testPath,
    required String testContent,
    required Set<String> used,
    required CompilationUnit unit,
    required List<int> lines,
  }) => used.isEmpty || _hasTests(testContent)
      ? ''
      : _examplesOf(projectPath, testPath, {
          ...used,
          for (final line in lines) ..._argumentNamesAt(unit, line),
        });

  /// The names of the arguments given in the declaration of [unit] at
  /// [line]: a test giving `includePreviews` too shows how to check it.
  static Set<String> _argumentNamesAt(CompilationUnit unit, int line) {
    final names = _ArgumentNames();
    for (final declaration in unit.declarations) {
      if (unit.lineInfo.lineAt(declaration.offset) <= line &&
          line <= unit.lineInfo.lineAt(declaration.end)) {
        declaration.accept(names);
      }
    }
    return names.found;
  }

  /// Whether [content], a test file's, declares a test.
  static bool _hasTests(String content) {
    final main = MirrorTest.mainBlockOf(parseDart(content).unit);
    return main != null && CoverageTestDraft.testsIn(main).isNotEmpty;
  }

  /// The tests of the project at [projectPath], but those of [testPath],
  /// using the most of [names], the longest first among equals, as it
  /// shows the most, with their files' imports: how the project builds what
  /// the gap needs.
  static String _examplesOf(
    String projectPath,
    String testPath,
    Set<String> names,
  ) {
    final found = <({int score, String test, String imports})>[];
    for (final path in ParsedSourceFile.handWritten(projectPath, const [
      ProjectPaths.testFolder,
    ])) {
      if (path == testPath) continue;
      final code = ProjectConfigReader.readIfExistsSync(path) ?? '';
      // Parsing every test file would take seconds
      if (!names.any(code.contains)) continue;
      final unit = parseDart(code).unit;
      final main = MirrorTest.mainBlockOf(unit);
      if (main == null) continue;
      final imports = [
        for (final import in unit.directives.whereType<ImportDirective>())
          import.toSource(),
      ].join('\n');
      for (final statement in CoverageTestDraft.testsIn(main)) {
        if (statement.length > AppMetric.aiCoverageExampleChars) continue;
        final score = {
          for (final token in identifierTokens(statement))
            if (names.contains(token.lexeme)) token.lexeme,
        }.length;
        if (score == 0) continue;
        found.add((
          score: score,
          test: code.substring(statement.offset, statement.end),
          imports: imports,
        ));
      }
    }
    found.sort(
      (a, b) => switch (b.score.compareTo(a.score)) {
        0 => b.test.length.compareTo(a.test.length),
        final order => order,
      },
    );
    return [
      for (final example in found.take(AppMetric.aiCoverageExamples))
        '${example.imports}\n\n${example.test}',
    ].join('\n\n');
  }
}

/// Collects the names of the arguments given by name.
class _ArgumentNames extends RecursiveAstVisitor<void> {
  /// The names found.
  final Set<String> found = {};

  @override
  void visitNamedArgument(NamedArgument node) {
    found.add(node.name.lexeme);
    super.visitNamedArgument(node);
  }
}
