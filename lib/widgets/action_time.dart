import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/clock_time.dart';
import 'package:fide/models/run_timing.dart';
import 'package:material_ui/material_ui.dart';

/// The time of a panel action, beside its title: while it runs, how long
/// it has run and how long it has left, from the time its last successful
/// run took (`0:42 · ~0:48 left`); once it has its result, how long it
/// took (`1:28`); idle, how long it should take (`~1:30`). Nothing for an
/// action never timed.
///
/// While the action runs it ticks every [AppDuration.elapsedTick],
/// rebuilding only itself.
class ActionTime extends StatefulWidget {
  /// Creates the time of an action at [status], whose last run is
  /// [timing], expected to take [expected].
  const ActionTime({
    super.key,
    required this.status,
    this.timing,
    this.expected,
    this.clock = DateTime.now,
  });

  /// Tells the time, for tests.
  final DateTime Function() clock;

  /// How long the action's last successful run took; null when it never
  /// succeeded.
  final Duration? expected;

  /// The action's status.
  final ActionStatus status;

  /// The action's last run; null when it has not run since the project
  /// opened.
  final RunTiming? timing;

  @override
  State<ActionTime> createState() => _ActionTimeState();
}

class _ActionTimeState extends State<ActionTime> {
  Timer? _ticker;
  @override
  void initState() {
    super.initState();
    _tickWhileRunning();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(ActionTime oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tickWhileRunning();
  }

  @override
  Widget build(BuildContext context) {
    final (label, tooltip) = _describe();
    if (label == null) return const SizedBox.shrink();
    return Tooltip(
      message: tooltip,
      child: Text(
        label,
        style: AppTextStyle.captionFigures.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// The label shown and its tooltip; no label when there is no time to
  /// tell.
  (String?, String) _describe() {
    final expected = widget.expected;
    final last = expected == null
        ? null
        : AppStrings.theLastRunTookElapsedLabel(expected.elapsedLabel);
    final timing = widget.timing;
    if (_running) {
      final elapsed = timing!.elapsedAt(widget.clock());
      final ran = elapsed.elapsedLabel;
      if (expected == null) return (ran, AppStrings.runningForRan(ran));
      final left = expected - elapsed;
      if (left.isNegative) {
        return (
          '$ran / ~${expected.elapsedLabel}',
          AppStrings.runningForRanLongerThanLast(ran, last),
        );
      }
      return (
        AppStrings.ranAndTimeLeft(
          ran,
          AppStrings.factSeparator,
          left.elapsedLabel,
        ),
        AppStrings.runningForAboutLeft(ran, left.elapsedLabel, last),
      );
    }
    final took = timing?.took;
    if (took != null && widget.status != ActionStatus.idle) {
      final verb = widget.status.isLive
          ? AppStrings.launchedIn
          : AppStrings.took;
      return (took.elapsedLabel, '$verb ${took.elapsedLabel}');
    }
    if (expected != null) {
      return ('~${expected.elapsedLabel}', AppStrings.expectedAsLast(last));
    }
    return (null, '');
  }

  /// Whether the action's run is still on its way to its result.
  bool get _running {
    final timing = widget.timing;
    return widget.status == ActionStatus.running &&
        timing != null &&
        !timing.isFinished;
  }

  /// Ticks every [AppDuration.elapsedTick] while the action runs, and
  /// stops once it doesn't.
  void _tickWhileRunning() {
    if (!_running) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    _ticker ??= Timer.periodic(AppDuration.elapsedTick, (_) => setState(() {}));
  }
}
