import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// The headline of the project overview: the quality score as a ring,
/// and beside it the verdict it gives, with how many things of each tone
/// are worth a look and how many are all good; under the ring when the
/// card is too narrow for the verdict beside it, so no word breaks.
class ProjectVerdictCard extends StatelessWidget {
  /// Creates the headline of [verdict].
  const ProjectVerdictCard(this.verdict, {super.key});

  /// The narrowest width with room for the verdict beside the ring.
  static const double _sideBySideWidth =
      AppSize.heroLogoHeight + AppSpacing.huge + AppSize.cardWidth;

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final ring = ScoreRing(verdict.quality.score, label: AppStrings.quality);
    return OutlinedSurface(
      child: LayoutBuilder(
        builder: (_ /*context*/, constraints) =>
            constraints.maxWidth < _sideBySideWidth
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xxLarge,
                children: [ring, _VerdictText(verdict)],
              )
            : Row(
                spacing: AppSpacing.huge,
                children: [
                  ring,
                  Expanded(child: _VerdictText(verdict)),
                ],
              ),
      ),
    );
  }
}

/// The verdict of [verdict], then how many things of each tone are worth
/// a look and how many are all good, each in its tone.
class _VerdictText extends StatelessWidget {
  const _VerdictText(this.verdict);

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final allGood = verdict.allGood.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.large,
      children: [
        Text(
          verdict.quality.needsAttention
              ? QualityStrings.needsAttention
              : QualityStrings.allChecksPass,
          style: AppTextStyle.headline,
        ),
        Wrap(
          spacing: AppSpacing.xxLarge,
          runSpacing: AppSpacing.medium,
          children: [
            for (final MapEntry(key: tone, value: count)
                in verdict.toLookByTone.entries)
              StatusIndicator.tone(tone, label: _countOf(tone, count)),
            if (verdict.toLookCount == 0)
              Text(
                QualityStrings.nothingWorthALook,
                style: AppTextStyle.secondary(context),
              ),
            if (allGood > 0)
              StatusIndicator.tone(
                StatusTone.success,
                label:
                    '${allGood.localized} ${AppStrings.allGood.toLowerCase()}',
              ),
          ],
        ),
      ],
    );
  }

  /// [count] things of [tone], such as `9 warnings`.
  static String _countOf(StatusTone tone, int count) =>
      count.count(switch (tone) {
        StatusTone.error => AppStrings.errorNoun,
        StatusTone.warning => AppStrings.warningNoun,
        _ => AppStrings.noteNoun,
      });
}
