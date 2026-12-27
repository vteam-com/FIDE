import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/project_config_reader.dart';

/// The test file the tests of a file of `lib` go to, and how code adds
/// tests to it: its mirror under `test/`, or a file beside it when the
/// mirror's `main` is no block.
abstract final class MirrorTest {
  /// What a new test file starts as.
  static const String _empty = 'void main() {\n}\n';

  /// The test file of the file at [path] of the project at [projectPath],
  /// with its content, an empty `main` when there is none yet; a file
  /// beside the mirror ends with [besideSuffix].
  static ({String path, String content}) of(
    String projectPath,
    String path, {
    required String besideSuffix,
  }) {
    final mirror = ProjectPaths(projectPath).mirrorTestOf(path);
    final existing = ProjectConfigReader.readIfExistsSync(mirror);
    if (existing == null || _mainOf(existing) != null) {
      return (path: mirror, content: existing ?? _empty);
    }
    final beside =
        mirror.substring(0, mirror.length - ProjectPaths.testSuffix.length) +
        besideSuffix;
    return (
      path: beside,
      content: ProjectConfigReader.readIfExistsSync(beside) ?? _empty,
    );
  }

  /// [content], a test file as [of] gives it, with [tests] added at the
  /// end of its `main`.
  static String withTests(String content, String tests) {
    final end = _mainOf(content)!.rightBracket.offset;
    return content.replaceRange(end, end, tests);
  }

  /// The block body of [content]'s `main`; null when it has none.
  static Block? _mainOf(String content) => mainBlockOf(parseDart(content).unit);

  /// The block body of [unit]'s `main`; null when it has none.
  static Block? mainBlockOf(CompilationUnit unit) {
    final main = unit.declarations
        .whereType<FunctionDeclaration>()
        .where((function) => function.name.lexeme == CodeTaxonomy.mainFunction)
        .firstOrNull;
    return switch (main?.functionExpression.body) {
      BlockFunctionBody(:final block) => block,
      _ => null,
    };
  }
}
