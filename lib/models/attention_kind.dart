import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';

/// What a thing worth a look on the project overview asks of the user,
/// the most pressing first: the overview tallies and groups them so.
enum AttentionKind {
  /// Something broken.
  error(RunStrings.errors, StatusTone.error),

  /// Something working that should be fixed.
  warning(RunStrings.warnings, StatusTone.warning),

  /// A hint of `dart analyze`, below a warning.
  lint(QualityStrings.lints, StatusTone.info),

  /// Something to do beside the code's own problems, such as upgrading a
  /// package or running the tests.
  action(QualityStrings.actions, StatusTone.neutral);

  const AttentionKind(this.label, this.tone);

  /// The kind of [issue]: its tone's, information being a lint when
  /// `dart analyze` tells it, else an action.
  static AttentionKind ofIssue(QualityIssue issue) => switch (issue.tone) {
    StatusTone.error => error,
    StatusTone.warning => warning,
    _ => issue.title == DartAnalysis.title ? lint : action,
  };

  /// What several of them are called, as a heading.
  final String label;

  /// The tone its tally shows in.
  final StatusTone tone;
}
