part of 'repeated_settings_analyzer.dart';

/// Resolves every hand-written Dart file of a project's `lib` folder for
/// the [RepeatedSettingsAnalyzer], feeding each to a [_CallCollector], and
/// records the dependencies between the files, so no fix adds a Layers
/// issue.
class _ProjectScan {
  _ProjectScan._(this.collector);

  /// The scheme of a package library's URI.
  static const String _packageScheme = 'package';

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

  /// Scans the `lib` folder of the project at [projectPath], resolved
  /// against the Dart SDK at [sdkPath].
  static Future<_ProjectScan> of(String projectPath, String sdkPath) async {
    final collection = AnalysisContextCollection(
      includedPaths: [p.join(projectPath, AppStrings.lib)],
      sdkPath: sdkPath,
    );
    final scan = _ProjectScan._(
      _CallCollector(
        projectPath,
        views: const FileLayoutAnalyzer().viewsOf(projectPath),
      ),
    );
    for (final context in collection.contexts) {
      final paths = context.contextRoot.analyzedFiles().toList()..sort();
      for (final path in paths) {
        if (!ParsedSourceFile.isHandWrittenDart(path)) continue;
        final result = await context.currentSession.getResolvedUnit(path);
        if (result is! ResolvedUnitResult) continue;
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
    packageName ??= library.isScheme(_packageScheme)
        ? library.pathSegments.first
        : null;
    final relative = ProjectPaths(projectPath).relativeOf(path);
    edges[relative] = ImportGraph.dependenciesIn(
      relative,
      result.unit,
      packageName: packageName,
    );
  }
}
