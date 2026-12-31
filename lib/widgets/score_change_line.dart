import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:material_ui/material_ui.dart';

/// What a task did for a score, under its outcome: `Quality 82% → 87%`,
/// the score after reading [AppStrings.pendingValue] until it is known.
class ScoreChangeLine extends StatelessWidget {
  /// Creates the line of the score [label], going from [before] to
  /// [after].
  const ScoreChangeLine({
    super.key,
    required this.label,
    required this.before,
    required this.after,
  });

  /// The score after the task, in percent; null until it is known.
  final int? after;

  /// The score before the task, in percent.
  final int before;

  /// What the score measures.
  final String label;

  @override
  Widget build(BuildContext context) {
    final after = this.after;
    final style = AppTextStyle.secondary(context);
    return Row(
      spacing: AppSpacing.medium,
      children: [
        Flexible(child: Text(label, style: style)),
        BadgeStatus.score(before),
        Text(QualityStrings.becomes, style: style),
        if (after != null)
          BadgeStatus.score(after)
        else
          Text(AppStrings.pendingValue, style: style),
      ],
    );
  }
}
