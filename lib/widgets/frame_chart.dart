import 'package:fide/constants/constants.dart';
import 'package:fide/models/app_frame.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

part 'frame_chart.painter.dart';

/// The time each of [frames] took, one bar each, the newest at the end: a
/// line marks the time a frame has, the bars past it, slow frames, in the
/// warning tone. A click on a bar picks its frame.
class FrameChart extends StatelessWidget {
  /// Creates the chart of [frames], the one numbered [pickedNumber]
  /// marked; [semanticsLabel] tells it to a screen reader.
  const FrameChart({
    super.key,
    required this.frames,
    required this.pickedNumber,
    required this.onPicked,
    required this.semanticsLabel,
  });

  /// The frames, oldest first.
  final List<AppFrame> frames;

  /// Called with the number of the frame clicked.
  final ValueChanged<int> onPicked;

  /// The number of the frame picked; null when none is.
  final int? pickedNumber;

  /// What the chart shows, in words.
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          label: semanticsLabel,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final index = _FrameChartPainter.frameAt(
                details.localPosition.dx,
                width,
                frames.length,
              );
              if (index != null) onPicked(frames[index].number);
            },
            child: CustomPaint(
              size: Size(width, AppSize.frameChartHeight),
              painter: _FrameChartPainter(
                frames: frames,
                pickedNumber: pickedNumber,
                color: StatusTone.success.readableIn(colors),
                slowColor: StatusTone.warning.readableIn(colors),
                pickedColor: colors.secondaryContainer,
                budgetColor: colors.outline,
              ),
            ),
          ),
        );
      },
    );
  }
}
