part of 'dead_parameter_analyzer.dart';

/// The dependencies between the files of a project's `lib` ([graph]), in
/// its package [packageName], which a fix importing a library must not
/// give a Layers issue fCheck reports.
class _Layers {
  _Layers(this.graph, this.packageName);

  /// The dependencies before any fix.
  final ImportGraph graph;

  /// The project's package name; null when it has none.
  final String? packageName;

  /// Throws a [_NoFix] when [edits] import into the file at the
  /// project-relative [path], whose code is [content], a library that
  /// gives the project a new Layers issue.
  void check(String path, String content, List<SourceEdit> edits) {
    final inFile = [
      for (final edit in edits)
        if (edit.path == path) edit,
    ];
    if (graph.edges.isEmpty || inFile.every((edit) => edit.importUri == null)) {
      return;
    }
    final changed = SourceFix('', inFile).applyTo({path: content}).contents;
    final added = graph.firstIssueAddedBy(changed, packageName: packageName);
    if (added != null) {
      throw _NoFix(QualityStrings.itsImportWouldAddALayers(added.message));
    }
  }
}
