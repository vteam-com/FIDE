import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/attention_kind.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/overview_progress.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widget_services/overview_facts.dart';
import 'package:fide/widgets/figure_stat.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/titled_group.dart';
import 'package:material_ui/material_ui.dart';

/// The hero of the project overview, whole from the moment the project
/// opens: a ring, the headline, the errors, warnings, lints and actions
/// tallied at its end, then, under a divider, the code at a glance. While
/// a check's first result is still to come, the ring fills with the checks
/// done and the headline says so; then they tell the quality score and its
/// verdict.
///
/// Each part goes under the one before when the card is too narrow for
/// both, so no word breaks.
class ProjectVerdictCard extends StatelessWidget {
  /// Creates the hero of [verdict], its checks as far as [progress].
  const ProjectVerdictCard(this.verdict, {super.key, required this.progress});

  /// The narrowest width with room for the headline beside the ring.
  static const double _sideBySideWidth =
      AppSize.heroLogoHeight + AppSpacing.huge + AppSize.cardWidth;

  /// The narrowest width with room for the tallies beside the headline.
  static const double _talliesBesideWidth =
      _sideBySideWidth + AppSpacing.huge + AppSize.cardWidth * 2;

  /// How far the checks are.
  final OverviewProgress progress;

  /// The verdict shown, from the checks done so far.
  final ProjectVerdict verdict;
  @override
  Widget build(BuildContext context) => OutlinedSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.large,
      children: [
        LayoutBuilder(
          builder: (_ /*context*/, constraints) =>
              _summary(constraints.maxWidth),
        ),
        const Divider(),
        _facts(),
      ],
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

  /// Whether the verdict is told: its score known, every check done.
  bool get _isFinal => verdict.quality != null && progress.isComplete;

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

  /// The ring, the headline and the tallies, side by side as far as
  /// [width] has room for them.
  Widget _summary(double width) {
    final tallies = _Tallies(verdict, isFinal: _isFinal);
    if (width < _sideBySideWidth) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xLarge,
        children: [
          _ring(),
          _Headline(verdict, progress, isFinal: _isFinal, isNarrow: true),
          tallies,
        ],
      );
    }
    final headline = _Headline(verdict, progress, isFinal: _isFinal);
    final isWide = width >= _talliesBesideWidth;
    return Row(
      spacing: AppSpacing.huge,
      children: [
        _ring(),
        Expanded(
          child: isWide
              ? headline
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.large,
                  children: [headline, tallies],
                ),
        ),
        if (isWide) tallies,
      ],
    );
  }
}

/// The headline, then what the checks are at.
class _Headline extends StatelessWidget {
  const _Headline(
    this.verdict,
    this.progress, {
    required this.isFinal,
    this.isNarrow = false,
  });

  /// Whether the verdict is told, rather than the checks still running.
  final bool isFinal;

  /// Whether the card is narrow, the headline then smaller, so no word
  /// breaks.
  final bool isNarrow;

  /// How far the checks are.
  final OverviewProgress progress;

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.tiny,
    children: [
      Text(
        !isFinal
            ? QualityStrings.checking
            : (verdict.quality?.needsAttention ?? false)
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
    ],
  );
}

/// How many things of each [AttentionKind] are worth a look.
class _Tallies extends StatelessWidget {
  const _Tallies(this.verdict, {required this.isFinal});

  /// Whether the verdict is told: until then, none reads as still to
  /// come, not as zero.
  final bool isFinal;

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.huge,
    runSpacing: AppSpacing.large,
    children: [for (final kind in AttentionKind.values) _tally(context, kind)],
  );

  /// How many things of [kind] were found so far: dimmed when none, else
  /// in its tone, a neutral one in the text's color, so it stands out.
  Widget _tally(BuildContext context, AttentionKind kind) {
    final colorScheme = Theme.of(context).colorScheme;
    final count = verdict.countOf(kind);
    return FigureStat(
      count == 0 && !isFinal ? AppStrings.pendingValue : count.localized,
      kind.label,
      color: count == 0
          ? colorScheme.onSurfaceVariant
          : kind.tone == StatusTone.neutral
          ? null
          : kind.tone.readableIn(colorScheme),
    );
  }
}
