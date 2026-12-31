import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/quality_baseline.dart';
import 'package:fide/widgets/quality_change_line.dart';
import 'package:fide/widgets/score_change_line.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// How a task changing the project's files ended, in its dialog in place
/// of its progress: [outcome] in its tone, then, when it succeeded, the
/// scores it changed ([ActionOutcome.changes]) and what it did for the
/// quality score ([QualityChangeLine]).
class TaskOutcomeView extends StatelessWidget {
  /// Creates the view of [outcome], the quality before the task being
  /// [baseline].
  const TaskOutcomeView(this.outcome, {super.key, required this.baseline});

  /// The quality before the task.
  final QualityBaseline baseline;

  /// How the task ended.
  final ActionOutcome outcome;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.large,
      children: [
        StatusIndicator.tone(outcome.tone, label: outcome.message),
        for (final (:label, :before, :after) in outcome.changes)
          ScoreChangeLine(label: label, before: before, after: after),
        if (outcome.succeeded) QualityChangeLine(baseline),
      ],
    );
  }
}
