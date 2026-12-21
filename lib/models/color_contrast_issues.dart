import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/color_contrast_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';

/// The color contrast analyzer's report as the project's quality shows it:
/// one issue listing every color below WCAG 2 level AA, and the
/// quality-score points they cost.
extension ColorContrastIssues on ColorContrastReport {
  /// The kind of problem the issue names.
  static const String title = QualityStrings.colorContrast;

  /// How to make colors read, as Markdown, for the user and the AI.
  static const String _guidance = QualityStrings.textNeedsAContrastOf;

  /// Quality-score points the findings cost, capped.
  int get deduction => QualityIssue.deductionOf(
    findings.length,
    points: AppMetric.colorContrastPoints,
    max: AppMetric.colorContrastPointsMax,
  );

  /// The issue listing every finding, located under the project folder
  /// [rootPath]; null when there is none.
  QualityIssue? issue(String rootPath) => findings.isEmpty
      ? null
      : QualityIssue(
          label: QualityIssue.deductionLabel(
            title,
            deduction,
            QualityStrings.colorsBelowWcagAa(
              findings.length.count(AppStrings.colorNoun),
            ),
          ),
          title: title,
          guidance: _guidance,
          rootPath: rootPath,
          quickFixes: [
            if (findings.any((finding) => finding.canFix)) QuickFix.fixContrast,
          ],
          // Code fixes what it can tell the color of; the AI the rest
          aiVerb: findings.every((finding) => finding.canFix)
              ? null
              : AppStrings.fix,
          findings: [
            for (final finding in findings)
              QualityFinding(location: finding.location, text: finding.message),
          ],
        );
}
