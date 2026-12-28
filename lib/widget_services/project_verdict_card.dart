import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/attention_kind.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/overview_progress.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/widget_services/overview_facts.dart';
import 'package:fide/widgets/figure_stat.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/titled_group.dart';
import 'package:material_ui/material_ui.dart';

/// The hero of the project overview, whole from the moment the project
/// opens: a ring, the headline and the errors, warnings, lints and actions
/// tallied beside it, then the code at a glance. While a check's first
/// result is still to come, the ring fills with the checks done and the
/// headline says so; then they tell the quality score and its verdict.
///
/// Each part goes under the one before when the card is too narrow for
/// both, so no word breaks.
class ProjectVerdictCard extends StatelessWidget {
  /// Creates the hero of [verdict], its checks as far as [progress].
  const ProjectVerdictCard(this.verdict, {super.key, required this.progress});

  /// The narrowest width with room for the facts beside the headline.
  static const double _factsBesideWidth =
      _sideBySideWidth + AppSpacing.huge + AppSize.cardWidth;

  /// The narrowest width with room for the headline beside the ring.
  static const double _sideBySideWidth =
      AppSize.heroLogoHeight + AppSpacing.huge + AppSize.cardWidth;

  /// How far the checks are.
  final OverviewProgress progress;

  /// The verdict shown, from the checks done so far.
  final ProjectVerdict verdict;
  @override
  Widget build(BuildContext context) => OutlinedSurface(
    child: LayoutBuilder(
      builder: (_ /*context*/, constraints) {
        final width = constraints.maxWidth;
        final facts = _facts();
        if (width >= _factsBesideWidth) {
          return Row(
            spacing: AppSpacing.huge,
            children: [
              _ring(),
              SizedBox(
                width: AppSize.cardWidth,
                child: _Summary(verdict, progress),
              ),
              Expanded(child: facts),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.xxLarge,
          children: [
            if (width >= _sideBySideWidth)
              Row(
                spacing: AppSpacing.huge,
                children: [
                  _ring(),
                  Expanded(child: _Summary(verdict, progress)),
                ],
              )
            else ...[
              _ring(),
              _Summary(verdict, progress, isNarrow: true),
            ],
            facts,
          ],
        );
      },
    ),
  );

  /// The code at a glance, copied once it is known.
  Widget _facts() => TitledGroup(
    QualityStrings.atAGlance,
    action: Visibility.maintain(
      visible: verdict.quality != null,
      child: CopyButton(text: () => verdict.factsText),
    ),
    children: [OverviewFacts(verdict.facts)],
  );

  /// The quality score once final, the checks done until then.
  Widget _ring() => switch (verdict.quality) {
    final quality? when progress.isComplete => ScoreRing(
      quality.score,
      label: AppStrings.quality,
    ),
    _ => ScoreRing.progress(
      progress.done,
      total: progress.checks.length,
      label: QualityStrings.checks,
    ),
  };
}

/// The headline, what the checks are at, then how many things of each
/// [AttentionKind] are worth a look.
class _Summary extends StatelessWidget {
  const _Summary(this.verdict, this.progress, {this.isNarrow = false});

  /// Whether the card is narrow, the headline then smaller, so no word
  /// breaks.
  final bool isNarrow;

  /// How far the checks are.
  final OverviewProgress progress;

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final quality = verdict.quality;
    final isFinal = quality != null && progress.isComplete;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.large,
      children: [
        Text(
          !isFinal
              ? QualityStrings.checking
              : quality.needsAttention
              ? QualityStrings.needsAttention
              : QualityStrings.allChecksPass,
          style: isNarrow ? AppTextStyle.headline : AppTextStyle.display,
        ),
        Text(
          !isFinal
              ? QualityStrings.resultsJoin
              : progress.isRunning
              ? QualityStrings.checkingAgain
              : QualityStrings.checksDone(progress.done.localized),
          style: AppTextStyle.secondaryBody(context),
        ),
        Wrap(
          spacing: AppSpacing.huge,
          runSpacing: AppSpacing.large,
          children: [
            for (final kind in AttentionKind.values)
              _tally(context, kind, isFinal: isFinal),
          ],
        ),
      ],
    );
  }

  /// How many things of [kind] were found so far, in its tone; none reads
  /// as still to come, not as zero, until the verdict [isFinal].
  Widget _tally(
    BuildContext context,
    AttentionKind kind, {
    required bool isFinal,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final count = verdict.countOf(kind);
    return FigureStat(
      count == 0 && !isFinal ? AppStrings.pendingValue : count.localized,
      kind.label,
      color: count == 0
          ? colorScheme.onSurfaceVariant
          : kind.tone.readableIn(colorScheme),
    );
  }
}
