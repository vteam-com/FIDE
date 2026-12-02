import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/repeated_string.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// fCheck's finding of [value] on [line] of [file], used as [role].
  fcheck.HardcodedStringIssue issue(
    String file,
    int line,
    String value, {
    fcheck.HardcodedStringRole role = fcheck.HardcodedStringRole.presentation,
    List<String> interpolations = const [],
  }) => fcheck.HardcodedStringIssue(
    filePath: file,
    lineNumber: line,
    value: value,
    site: fcheck.HardcodedStringSite(
      offset: line,
      length: value.length,
      textParts: [value],
      interpolations: interpolations,
      isWidgetOutput: true,
      role: role,
    ),
  );

  /// fCheck's metrics of [issues], in a project localizing or not.
  fcheck.ProjectMetrics metricsOf(
    List<fcheck.HardcodedStringIssue> issues, {
    bool usesLocalization = false,
  }) => fcheck.ProjectMetrics(
    totalFolders: 0,
    totalFiles: 0,
    totalDartFiles: 0,
    totalLinesOfCode: 0,
    totalCommentLines: 0,
    fileMetrics: const [],
    secretIssues: const [],
    hardcodedStringIssues: issues,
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

  final issues = [
    issue('lib/a.dart', 3, 'Cancel'),
    issue('lib/b.dart', 1, 'Cancel'),
    issue('lib/a.dart', 9, 'userId', role: fcheck.HardcodedStringRole.data),
    issue('lib/a.dart', 12, 'userId', role: fcheck.HardcodedStringRole.data),
    issue('lib/a.dart', 20, 'Once'),
    issue('lib/b.dart', 4, ': '),
    issue('lib/c.dart', 4, ': '),
    issue('lib/b.dart', 8, 'Hi ', interpolations: const ['name']),
    issue('lib/c.dart', 8, 'Hi ', interpolations: const ['name']),
  ];

  test('groups values written twice or more, across files first', () {
    final repeated = RepeatedString.allIn(metricsOf(issues));

    expect([for (final group in repeated) group.value], ['Cancel', 'userId']);
    expect(repeated.first.fileCount, 2);
    expect(repeated.last.isData, isTrue);
  });

  test('keeps only data ids when the project localizes', () {
    final repeated = RepeatedString.allIn(
      metricsOf(issues, usesLocalization: true),
    );

    expect([for (final group in repeated) group.value], ['userId']);
  });
}
