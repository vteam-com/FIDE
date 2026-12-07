import 'package:fide/models/command_runs.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/task_durations_notifier.dart';
import 'package:fide/widgets/action_list.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// [ActionList] for actions run by [commandRunnerProvider]: each shows its
/// run's status and time, with how long it should take, and stops its
/// process.
class CommandActionList extends ConsumerWidget {
  /// Creates the list of [actions], which write to log [logKey].
  const CommandActionList({
    super.key,
    required this.actions,
    required this.logKey,
  });

  /// The actions, in display order; their status comes from the runner.
  final List<PanelAction> actions;

  /// The log the actions write to, which keys the times they took
  /// ([CommandRunner.timingKey]).
  final String logKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only the statuses: log lines don't rebuild the buttons
    final runs = CommandRuns(
      statuses: ref.watch(
        commandRunnerProvider.select((runs) => runs.statuses),
      ),
      timings: ref.watch(commandRunnerProvider.select((runs) => runs.timings)),
    );
    final durations = ref.watch(taskDurationsProvider);
    final runner = ref.read(commandRunnerProvider.notifier);
    return ActionList(
      actions: [
        for (final action in actions) _withRun(action, runs, durations, runner),
      ],
    );
  }

  /// [action] with its run in [runs]: its status, stopped by [runner], and
  /// its timing, expected to take what [durations] holds for it.
  PanelAction _withRun(
    PanelAction action,
    CommandRuns runs,
    Map<String, Duration> durations,
    CommandRunner runner,
  ) {
    final key = CommandRunner.timingKey(logKey, action.id);
    return action.withProgress(
      runs.statusOf(action.id),
      onStop: () => runner.stop(action.id),
      timing: runs.timings[key],
      expected: durations[key],
    );
  }
}
