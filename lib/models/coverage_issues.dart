import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';

/// The coverage report as issues, for the AI agent to tell what no test
/// runs. No part of the project's quality, whose score coverage doesn't
/// lower.
extension CoverageIssues on CoverageReport {
  /// The share of the lines the tests run, then an issue for each kind of
  /// code they don't, each declaration with its lines, and one for the
  /// files no test loads; none before the coverage is measured.
  List<QualityIssue> get issues => [
    if (hasReport) ...[
      _issue(TestStrings.coveragePercent(percent.percent)),
      for (final step in steps)
        _issue(
          AppStrings.countedTitle(
            step.kind.title,
            step.gaps.length.count(AppStrings.declarationNoun),
          ),
          [
            for (final gap in step.gaps)
              QualityFinding(
                location: gap.location,
                text: TestStrings.gapLines(gap.name, gap.ranges),
              ),
          ],
        ),
      if (notMeasured.isNotEmpty)
        _issue(
          AppStrings.countedTitle(
            TestStrings.filesNoTestLoads,
            notMeasured.length.count(AppStrings.fileNoun),
          ),
          [
            for (final file in notMeasured)
              QualityFinding(
                location: SourceLocation(file.path, 1),
                text: TestStrings.neverLoaded,
              ),
          ],
        ),
    ],
  ];

  /// The issue [label] listing [findings].
  QualityIssue _issue(
    String label, [
    List<QualityFinding> findings = const [],
  ]) => QualityIssue(
    label: label,
    tone: StatusTone.info,
    rootPath: rootPath,
    findings: findings,
    aiVerb: null,
  );
}
