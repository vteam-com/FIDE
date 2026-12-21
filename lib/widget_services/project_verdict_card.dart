import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/score_gauge.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:material_ui/material_ui.dart';

/// The headline of the project overview: the quality score as a ring,
/// the verdict it gives with how many things are worth a look, and the
/// other scores as gauges beside it; above them when the card is too
/// narrow for a gauge beside the ring, so no word breaks.
class ProjectVerdictCard extends StatelessWidget {
  /// Creates the headline of [verdict].
  const ProjectVerdictCard(this.verdict, {super.key});

  /// The narrowest width with room for a gauge beside the ring.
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

/// The verdict of [verdict] with how many things are worth a look, then
/// the other scores as gauges.
class _VerdictText extends StatelessWidget {
  const _VerdictText(this.verdict);

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final toLook = verdict.toLookCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.large,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.tiny,
          children: [
            Text(
              verdict.quality.needsAttention
                  ? AppStrings.needsAttention
                  : AppStrings.allChecksPass,
              style: AppTextStyle.headline,
            ),
            Text(
              toLook == 0
                  ? AppStrings.nothingWorthALook
                  : '${toLook.count('thing')} '
                        '${AppStrings.worthALook.toLowerCase()}',
              style: AppTextStyle.secondary(context),
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.xxLarge,
          runSpacing: AppSpacing.large,
          children: [
            for (final gauge in verdict.gauges)
              SizedBox(
                width: AppSize.cardWidth,
                child: ScoreGauge(
                  label: gauge.kind.label,
                  score: gauge.score ?? AppMetric.maxScore,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
