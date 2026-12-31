import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A thin indeterminate horizontal bar telling that a panel is working:
/// the one progress indicator of a panel busy with a single task, drawn
/// across the top edge of its content, right under its header; or, for a
/// task telling how far it is, a still one filled that far.
///
/// The bar moves on its own layer, so each frame repaints the bar alone,
/// not the content under it.
class BusyBar extends StatelessWidget {
  /// Creates the bar alone.
  const BusyBar({super.key})
    : busy = true,
      child = null,
      progress = null,
      color = null;

  /// Creates the bar filled to [progress], from 0 to 1, in [color].
  const BusyBar.progress(
    double this.progress, {
    super.key,
    required Color this.color,
  }) : busy = true,
       child = null;

  /// Creates [child] with the bar across its top edge while [busy].
  const BusyBar.over({
    super.key,
    required this.busy,
    required Widget this.child,
  }) : progress = null,
       color = null;

  /// Whether the bar shows.
  final bool busy;

  /// The content under the bar; the bar alone when null.
  final Widget? child;

  /// The color of a bar telling its [progress]; the theme's when null.
  final Color? color;

  /// How far the work is, from 0 to 1; null when it can't tell.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    final bar = RepaintBoundary(
      child: LinearProgressIndicator(
        value: progress,
        color: color,
        minHeight: AppBorderWidth.medium,
        // How much is left shows; there is none to tell without progress
        backgroundColor: progress == null
            ? Colors.transparent
            : Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
    );
    final child = this.child;
    if (child == null) return bar;
    return Stack(
      // The content keeps the constraints it would get without the bar
      fit: StackFit.passthrough,
      children: [
        child,
        if (busy) Positioned(top: 0, left: 0, right: 0, child: bar),
      ],
    );
  }
}
