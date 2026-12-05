import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:path/path.dart' as p;

/// What fCheck's analysis tells of the project's code that sorts its
/// coverage gaps by what closes them, as plain data a background isolate
/// reads: the code nothing uses and the files tests import.
class CoverageHints {
  /// Creates the hints.
  const CoverageHints({
    this.deadFiles = const {},
    this.deadLines = const {},
    this.testedFiles = const {},
  });

  /// The hints of fCheck's [metrics].
  factory CoverageHints.of(fcheck.ProjectMetrics metrics) {
    String absolute(String path) => p.normalize(
      p.isAbsolute(path) ? path : p.join(metrics.analysisRootPath, path),
    );
    final deadLines = <String, Set<int>>{};
    for (final issue in metrics.deadCodeIssues) {
      final line = issue.lineNumber;
      // An unused local leaves the code around it running
      if (line == null ||
          issue.type == fcheck.DeadCodeIssueType.deadFile ||
          issue.type == fcheck.DeadCodeIssueType.unusedVariable) {
        continue;
      }
      (deadLines[absolute(issue.filePath)] ??= {}).add(line);
    }
    return CoverageHints(
      deadFiles: {
        for (final issue in metrics.deadCodeIssues)
          if (issue.type == fcheck.DeadCodeIssueType.deadFile)
            absolute(issue.filePath),
      },
      deadLines: deadLines,
      testedFiles: {
        for (final path in metrics.testConsumedPaths) absolute(path),
      },
    );
  }

  /// The files nothing imports, by absolute path.
  final Set<String> deadFiles;

  /// The lines declaring the classes and functions nothing uses, by
  /// absolute file path.
  final Map<String, Set<int>> deadLines;

  /// The files a test imports, directly or not, by absolute path.
  final Set<String> testedFiles;
}
