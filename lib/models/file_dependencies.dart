import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';

/// What a Dart file of the project depends on and what depends on it,
/// through imports, exports and parts, every path relative to the project
/// root and each list sorted.
class FileDependencies {
  /// Creates the dependencies of the file at [path].
  const FileDependencies({
    required this.path,
    required this.imports,
    required this.importers,
    required this.indirect,
    required this.tests,
  });

  /// The dependencies [graph] tells of the file at [path]; null when the
  /// graph doesn't hold it.
  static FileDependencies? of(ImportGraph graph, String path) {
    final targets = graph.edges[path];
    if (targets == null) return null;
    final direct = graph.importers()[path] ?? const <String>{};
    final reaching = graph.reaching([path])..remove(path);
    return FileDependencies(
      path: path,
      imports: targets.where(graph.edges.containsKey).toList()..sort(),
      importers: [
        for (final file in direct)
          if (!ProjectPaths.isTestPath(file)) file,
      ]..sort(),
      indirect: [
        for (final file in reaching)
          if (!direct.contains(file) && !ProjectPaths.isTestPath(file)) file,
      ]..sort(),
      tests: reaching.where(ProjectPaths.isTestPath).toList()..sort(),
    );
  }

  /// The file.
  final String path;

  /// The project's files it imports, exports or has as parts.
  final List<String> imports;

  /// The files outside the tests importing, exporting or holding it as a
  /// part.
  final List<String> importers;

  /// The files outside the tests depending on it only through others.
  final List<String> indirect;

  /// The files of the tests depending on it, directly or through others.
  final List<String> tests;
}
