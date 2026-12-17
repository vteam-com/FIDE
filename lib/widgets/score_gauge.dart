import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// A score out of [AppMetric.maxScore] on one line, [label] then the
/// figure, over a bar filled that far in the tone of
/// [StatusTone.ofScore]: one of the gauges beside a page's headline score.
class ScoreGauge extends StatelessWidget {
  /// Creates the gauge of [score], named [label].
  const ScoreGauge({super.key, required this.label, required this.score});

  /// What the score measures.
  final String label;

  /// The score shown, from 0 to [AppMetric.maxScore].
  final int score;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tone = AppTheme.readable(
      StatusTone.ofScore(score).color,
      colorScheme,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tiny,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: AppTextStyle.body)),
            Text('$score%', style: AppTextStyle.bodyStrong),
          ],
        ),
        LinearProgressIndicator(
          value: score / AppMetric.maxScore,
          minHeight: AppSpacing.tiny,
          borderRadius: AppRadius.mark,
          color: tone,
          // The stop marking the track's end in the score's tone, as its
          // bar, not the theme's primary color
          stopIndicatorColor: tone,
          backgroundColor: colorScheme.surfaceContainerHighest,
        ),
      ],
    );
  }
}
