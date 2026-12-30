import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/models/status_tone.dart';

/// The Spelling check's report as one issue, for the AI agent, which tells
/// the misspelled words from the names no dictionary knows. No part of the
/// project's quality, whose score such names would lower.
extension SpellingIssues on SpellingReport {
  /// The issue listing every place of a word no dictionary knows, its text
  /// the word; null when every word is known.
  QualityIssue? get issue => findings.isEmpty
      ? null
      : QualityIssue(
          label: AppStrings.countedTitle(
            AppStrings.spelling,
            misspelled.length.count(AppStrings.unknownWordNoun),
          ),
          title: AppStrings.spelling,
          tone: StatusTone.info,
          rootPath: rootPath,
          // Only the user, or the AI asked to, tells a typo from a name
          aiVerb: null,
          findings: [
            for (final finding in findings)
              QualityFinding(location: finding.location, text: finding.word),
          ],
        );
}
