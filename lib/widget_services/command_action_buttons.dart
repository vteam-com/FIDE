import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/command_runs.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/task_durations_notifier.dart';
import 'package:fide/widgets/action_time.dart';
import 'package:fide/widgets/bullet_list.dart';
import 'package:fide/widgets/button_wrap.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// [actions] with their runs in [commandRunnerProvider], watched through
/// [ref]: each one's status, stopped by the runner, and its timing,
/// expected to take what its last successful run took in log [logKey]
/// ([CommandRunner.timingKey]). Only the statuses and timings are
/// watched: log lines don't rebuild the widget showing the actions.
List<PanelAction> _withCommandRuns(
  WidgetRef ref,
  List<PanelAction> actions,
  String logKey,
) {
  final runs = CommandRuns(
    statuses: ref.watch(commandRunnerProvider.select((runs) => runs.statuses)),
    timings: ref.watch(commandRunnerProvider.select((runs) => runs.timings)),
  );
  final durations = ref.watch(taskDurationsProvider);
  final runner = ref.read(commandRunnerProvider.notifier);
  return [
    for (final action in actions)
      action.withProgress(
        runs.statusOf(action.id),
        onStop: () => runner.stop(action.id),
        timing: runs.timings[CommandRunner.timingKey(logKey, action.id)],
        expected: durations[CommandRunner.timingKey(logKey, action.id)],
      ),
  ];
}

/// Actions run by [commandRunnerProvider] as one row of labeled
/// [TaskButton]s, wrapping when the panel is narrow: each names its
/// action, rings while it runs and turns into its Stop, its tooltip
/// telling what it does; the time of the action in progress follows
/// them ([ActionTime]). An action that can't run (no `onRun`) shows
/// disabled.
class CommandActionButtons extends ConsumerWidget {
  /// Creates the buttons of [actions], which write to log [logKey].
  const CommandActionButtons({
    super.key,
    required this.actions,
    required this.logKey,
  });

  /// The actions, in display order; their status comes from the runner.
  final List<PanelAction> actions;

  /// The log the actions write to, which keys the times they took.
  final String logKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = _withCommandRuns(ref, actions, logKey);
    final inProgress = shown.where((action) => action.isRunning).firstOrNull;
    return ButtonWrap(
      children: [
        for (final action in shown) _buildButton(action),
        if (inProgress != null)
          ActionTime(
            status: inProgress.status,
            timing: inProgress.timing,
            expected: inProgress.expected,
          ),
      ],
    );
  }

  /// The button of [action], its icon its result's mark once finished.
  Widget _buildButton(PanelAction action) {
    return TaskButton(
      key: ValueKey(action.id),
      icon: action.status.resultTone?.icon ?? action.icon,
      label: action.title,
      tooltip: [
        [
          action.description,
          ?action.status.resultLabel,
        ].join(AppStrings.factSeparator),
        BulletList.text(action.details),
      ].join('\n'),
      stopTooltip: RunStrings.stopTask(action.title),
      running: action.isRunning,
      live: action.status.isLive,
      onRun: action.onRun,
      onStop: action.onStop,
    );
  }
}
