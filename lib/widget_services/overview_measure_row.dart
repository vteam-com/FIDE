import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/providers/overview_navigation.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// An [OverviewMeasure] as one [TreeRow] of the project overview, as an
/// `IssueRow` shows an issue: its tone's icon, its name, in its tone's
/// color while worth a look, its facts dimmed after it, its score as a
/// tag, and a Review chevron opening the view or tab reviewing it in
/// full, as clicking the row does.
class OverviewMeasureRow extends ConsumerWidget {
  /// Creates the row of [measure].
  const OverviewMeasureRow(this.measure, {super.key});

  /// The measure shown.
  final OverviewMeasure measure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = measure.kind;
    final tone = measure.tone;
    void review() => reviewOverviewMeasure(ref.read, kind);
    return TreeRow(
      icon: StatusIndicator.tone(tone),
      name: kind.label,
      detail: measure.facts.isEmpty
          ? null
          : measure.facts.join(AppStrings.factSeparator),
      nameStyle: measure.isGood ? null : tone.toned(context, AppTextStyle.body),
      // The line is the whole message, read in full however narrow
      wraps: true,
      onTap: review,
      trailing: [?_scoreOf(measure)],
      actions: [
        CompactIconButton(
          icon: AppIcon.review,
          tooltip: QualityStrings.review,
          onPressed: review,
        ),
      ],
    );
  }

  /// The tag of [measure]'s score, in the measure's tone, so a score
  /// worth a look never reads as all good; null for a measure without one.
  static Widget? _scoreOf(OverviewMeasure measure) {
    final score = measure.score;
    return score == null
        ? null
        : BadgeStatus.tone(measure.tone, text: score.percent);
  }
}
