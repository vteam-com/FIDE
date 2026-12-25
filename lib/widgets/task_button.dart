import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/task_ring.dart';
import 'package:material_ui/material_ui.dart';

/// The one button for a task the user starts with a click, such as Build,
/// Run or Test, Send in the AI prompt, writing the commit message with AI,
/// or a panel's Refresh.
///
/// Idle, a round tonal button showing the task's [icon], or, when
/// [prominent], one filled with the theme's accent color. While [running],
/// a ring spins around it, the task's only progress indicator, and a red
/// Stop takes its place, or, for a task that can't be stopped (no
/// [onStop]), the disabled [icon]; the ring stops once the task is
/// [live], such as an app that has launched and runs until stopped.
///
/// Given a [label], where the row has room for it, it reads as a tonal (or
/// filled, when [prominent]) button of [icon] and [label], the ring
/// spinning around its icon, for tasks whose glyphs alone look alike,
/// such as Pull and Push; it keeps its [label] while running, its icon
/// turning into the red Stop, so the user still sees which task runs.
class TaskButton extends StatelessWidget {
  /// Creates the button starting the task with [onRun] and stopping it
  /// with [onStop].
  const TaskButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onRun,
    this.label,
    this.onStop,
    this.running = false,
    this.live = false,
    this.prominent = false,
    this.stopTooltip = AppStrings.stopEsc,
  });

  /// Both buttons as drawn, on every platform: no touch target padding
  /// around them.
  static const ButtonStyle _shrinkWrapped = ButtonStyle(
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// Glyph of the idle button, naming the task.
  final IconData icon;

  /// Text after [icon] naming the task; an icon-only button when null.
  final String? label;

  /// Whether the running task is past its startup, which stops the ring.
  final bool live;

  /// Starts the task; the idle button is disabled when null.
  final VoidCallback? onRun;

  /// Stops the task; null for a task that can't be stopped, which shows
  /// its disabled [icon] while it runs.
  final VoidCallback? onStop;

  /// Whether the idle button asks for attention, filled with the theme's
  /// accent color rather than tonal, for a task waiting for the user,
  /// such as installing a newer release.
  final bool prominent;

  /// Whether the task is in progress, showing Stop.
  final bool running;

  /// Hover text of the Stop button.
  final String stopTooltip;

  /// Hover text of the idle button, naming the task.
  final String tooltip;
  @override
  Widget build(BuildContext context) {
    const constraints = BoxConstraints.tightFor(
      width: AppSize.compactControl,
      height: AppSize.compactControl,
    );
    final onStop = this.onStop;
    final label = this.label;
    if (label != null) return _buildLabeled(label);
    final button = running && onStop != null
        ? CompactIconButton(
            icon: AppIcon.stop,
            tooltip: stopTooltip,
            onPressed: onStop,
            fill: StatusTone.error.color,
          )
        // Both styles take the same arguments
        : (prominent ? IconButton.filled : IconButton.filledTonal)(
            onPressed: running ? null : onRun,
            tooltip: tooltip,
            constraints: constraints,
            padding: EdgeInsets.zero,
            style: _shrinkWrapped,
            icon: Icon(icon, size: AppIconSize.medium),
          );
    return TaskRing(
      size: AppSize.actionButtonRing,
      spinning: running && !live,
      child: button,
    );
  }

  /// The button showing [label] after [icon], the ring around the icon;
  /// while running, [label] after the red Stop when it can stop.
  Widget _buildLabeled(String label) {
    final onStop = this.onStop;
    final stops = running && onStop != null;
    return Tooltip(
      message: stops ? stopTooltip : tooltip,
      // Both constructors take the same arguments
      child: (prominent ? FilledButton.icon : FilledButton.tonalIcon)(
        onPressed: stops ? onStop : (running ? null : onRun),
        icon: TaskRing(
          size: AppIconSize.large,
          spinning: running && !live,
          child: stops
              ? const _StopDisc()
              : Icon(icon, size: AppIconSize.medium),
        ),
        label: Text(label),
      ),
    );
  }
}

/// The red Stop inside a labeled [TaskButton] while its task runs: the
/// icon-only button's filled circle, at the size of the glyph it replaces.
class _StopDisc extends StatelessWidget {
  const _StopDisc();

  @override
  Widget build(BuildContext context) {
    final fill = StatusTone.error.color;
    return Container(
      width: AppIconSize.medium,
      height: AppIconSize.medium,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: Icon(
        AppIcon.stop,
        size: AppIconSize.small,
        color: AppTheme.onFill(fill),
      ),
    );
  }
}
