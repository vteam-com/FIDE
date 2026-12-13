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
/// other scores as gauges beside it.
class ProjectVerdictCard extends StatelessWidget {
  /// Creates the headline of [verdict].
  const ProjectVerdictCard(this.verdict, {super.key});

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) {
    final verdict = this.verdict;
    final toLook = verdict.toLookCount;
    return OutlinedSurface(
      child: Row(
        spacing: AppSpacing.huge,
        children: [
          ScoreRing(verdict.quality.score, label: AppStrings.quality),
          Expanded(
            child: Column(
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
            ),
          ),
        ],
      ),
    );
  }
}
