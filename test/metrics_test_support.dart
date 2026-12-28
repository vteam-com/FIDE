import 'package:fcheck/fcheck.dart' as fcheck;

/// fCheck's metrics of a Flutter app with no code, finding only
/// [hardcodedStrings], and localizing when [usesLocalization].
fcheck.ProjectMetrics metricsOf({
  List<fcheck.HardcodedStringIssue> hardcodedStrings = const [],
  bool usesLocalization = false,
}) => fcheck.ProjectMetrics(
  totalFolders: 0,
  totalFiles: 0,
  totalDartFiles: 0,
  totalLinesOfCode: 0,
  totalCommentLines: 0,
  fileMetrics: const [],
  secretIssues: const [],
  hardcodedStringIssues: hardcodedStrings,
  magicNumberIssues: const [],
  sourceSortIssues: const [],
  layersIssues: const [],
  deadCodeIssues: const [],
  duplicateCodeIssues: const [],
  documentationIssues: const [],
  localizationIssues: const [],
  layersEdgeCount: 0,
  layersCount: 0,
  dependencyGraph: const {},
  projectName: 'app',
  version: '1.0.0',
  projectType: fcheck.ProjectType.flutter,
  usesLocalization: usesLocalization,
);
