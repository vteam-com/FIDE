part of 'repeated_settings_analyzer.dart';

/// Resolves every hand-written Dart file of a project's `lib` folder for
/// the [RepeatedSettingsAnalyzer], feeding each to a [_CallCollector], and
/// records the dependencies between the files, so no fix adds a Layers
/// issue.
class _ProjectScan {
  _ProjectScan._(this.collector);

  /// What the files build and declare.
  final _CallCollector collector;

  /// How many files were resolved.
  int fileCount = 0;

  /// The project-relative files each project-relative file depends on.
  final Map<String, Set<String>> edges = {};

  /// The project's package name, from its first library; null when it has
  /// none.
  String? packageName;

  /// The dependencies between the files, as fCheck's Layers check reads
  /// them.
  ImportGraph get graph => ImportGraph(edges);

  /// Scans the `lib` folder of the project at [projectPath], its code
  /// resolved by [units].
  static Future<_ProjectScan> of(
    String projectPath,
    ResolvedUnits units,
  ) async {
    final scan = _ProjectScan._(
      _CallCollector(
        projectPath,
        views: const FileLayoutAnalyzer().viewsOf(projectPath),
      ),
    );
    final lib = p.join(projectPath, ProjectPaths.libFolder);
    for (final path in units.dartFilesUnder([lib])) {
      if (!ParsedSourceFile.isHandWrittenDart(path)) continue;
      if (await units.unitOf(path) case final result?) {
        scan._add(projectPath, path, result);
      }
    }
    return scan;
  }

  /// Collects [result], the resolved file at [path], and its
  /// dependencies.
  void _add(String projectPath, String path, ResolvedUnitResult result) {
    fileCount++;
    collector.collect(result);
    final library = result.libraryElement.uri;
    packageName ??= packageOfUri('$library');
    final relative = ProjectPaths(projectPath).relativeOf(path);
    edges[relative] = ImportGraph.dependenciesIn(
      relative,
      result.unit,
      packageName: packageName,
    );
  }
}
