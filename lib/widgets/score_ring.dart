import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// A score out of [AppMetric.maxScore] as a ring filled that far, in the
/// tone of [StatusTone.ofScore], the figure and [label] inside: the
/// headline of a page summing up a project, as tall as its logo; while
/// the checks behind the score run, how many are done instead.
class ScoreRing extends StatelessWidget {
  /// Creates the ring of the score [value], named [label].
  const ScoreRing(this.value, {super.key, required this.label})
    : total = AppMetric.maxScore,
      _isScore = true;

  /// Creates the ring of [value] checks done out of [total], in the
  /// primary color, as they are no score yet.
  const ScoreRing.progress(
    this.value, {
    super.key,
    required this.total,
    required this.label,
  }) : _isScore = false;

  /// Whether [value] is a score, rather than progress.
  final bool _isScore;

  /// Thickness of the ring.
  static const double _stroke = AppSpacing.medium;

  /// What the score measures, under the figure.
  final String label;

  /// What fills the ring, at least 1.
  final int total;

  /// The score, or how many checks are done, from 0 to [total].
  final int value;
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: AppSize.heroLogoHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: value / total,
            strokeWidth: _stroke,
            strokeAlign: CircularProgressIndicator.strokeAlignInside,
            color: _isScore
                ? StatusTone.ofScore(value).readableIn(colorScheme)
                : colorScheme.primary,
            backgroundColor: colorScheme.surfaceContainerHighest,
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _isScore ? '$value' : '$value/$total',
                style: AppTextStyle.headline,
              ),
              Text(label, style: AppTextStyle.secondary(context)),
            ],
          ),
        ],
      ),
    );
  }
}
