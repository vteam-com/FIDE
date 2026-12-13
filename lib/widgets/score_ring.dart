import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// A score out of [AppMetric.maxScore] as a ring filled that far, in the
/// tone of [StatusTone.ofScore], the figure and [label] inside: the
/// headline of a page summing up a project, as tall as its logo.
class ScoreRing extends StatelessWidget {
  /// Creates the ring of [score], named [label].
  const ScoreRing(this.score, {super.key, required this.label});

  /// Thickness of the ring.
  static const double _stroke = AppSpacing.medium;

  /// What the score measures, under the figure.
  final String label;

  /// The score shown, from 0 to [AppMetric.maxScore].
  final int score;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: AppSize.heroLogoHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: score / AppMetric.maxScore,
            strokeWidth: _stroke,
            strokeAlign: CircularProgressIndicator.strokeAlignInside,
            color: AppTheme.readable(
              StatusTone.ofScore(score).color,
              colorScheme,
            ),
            backgroundColor: colorScheme.surfaceContainerHighest,
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$score', style: AppTextStyle.headline),
              Text(label, style: AppTextStyle.secondary(context)),
            ],
          ),
        ],
      ),
    );
  }
}
