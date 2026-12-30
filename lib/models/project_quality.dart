import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:flutter/foundation.dart';

/// The open project's one quality picture, the same wherever it shows (the
/// title bar's score, the overview, the Info tab, the editor): fCheck's
/// score less what `dart analyze`'s diagnostics and the colors below WCAG 2
/// level AA cost, over every issue found by fCheck, `dart analyze`, the
/// color contrast analyzer and the project's health checks.
///
/// Two qualities of the same score and issues are equal, so an analysis
/// run again finding the same notifies nothing showing the quality.
@immutable
class ProjectQuality {
  /// Creates the quality of [score] with [issues].
  const ProjectQuality({required this.score, required this.issues});

  /// Every problem found, the most pressing first.
  final List<QualityIssue> issues;

  /// fCheck's compliance score less the deductions of `dart analyze` and
  /// the color contrast analyzer, from 0 to [AppMetric.maxScore].
  final int score;

  @override
  int get hashCode => Object.hash(score, Object.hashAll(issues));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectQuality &&
          other.score == score &&
          listEquals(other.issues, issues);

  /// The issues as text to share ([QualityIssue.shareTextOf]): what Copy
  /// Findings copies of the Test tab's Quality view.
  String get shareText => QualityIssue.shareTextOf(issues);

  /// Whether the score is below [AppMetric.maxScore] or a warning or error
  /// was found; information, such as large files, lists without asking.
  bool get needsAttention =>
      score < AppMetric.maxScore ||
      issues.any((issue) => issue.tone.needsAttention);

  /// The score, then the most pressing issue on one line with how many
  /// others there are: the title bar score's tooltip.
  String get summary {
    final first = issues.firstOrNull;
    final others = issues.length - 1;
    return [
      QualityStrings.qualityScore(score.percent),
      if (first != null)
        others > 0
            ? QualityStrings.firstLabelLocalizedMore(
                first.label,
                others.localized,
              )
            : first.label,
    ].join('\n');
  }
}
