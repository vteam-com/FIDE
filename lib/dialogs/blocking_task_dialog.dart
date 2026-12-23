import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/quality_baseline.dart';
import 'package:fide/providers/quality_baseline_reader.dart';
import 'package:fide/providers/saves_hold.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/widgets/app_dialog.dart';
import 'package:fide/widgets/blocking_task_progress.dart';
import 'package:fide/widgets/dialog_question.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:fide/widgets/task_outcome_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The dialog blocking the app, over a scrim, while a task changes the
/// project's files, so nothing else edits them meanwhile: the task's
/// [title], then, in the same frame, the confirmation the task asks
/// ([BlockingTask.confirm]) and the step it is at under a [BusyBar], with
/// Cancel, which asks the task to stop after its current step. As wide as
/// the issue details opening it, so a fix reads as one dialog going from
/// the problem to the plan to the steps. Nothing dismisses it but the task
/// ending, or, for a task run by [runToOutcome], Close under the outcome
/// it shows in place of its progress, with what the task did for the
/// quality score ([TaskOutcomeView]).
class BlockingTaskDialog extends StatefulWidget {
  /// Creates the dialog of [task], titled [title], the quality before the
  /// task being [baseline].
  const BlockingTaskDialog({
    super.key,
    required this.title,
    required this.task,
    required this.baseline,
  });

  /// The quality before the task, which its outcome compares the score
  /// after it with.
  final QualityBaseline baseline;

  /// The step shown once Cancel was pressed, until the task stops.
  static const String cancellingStep = AppStrings.cancellingAfterThisStep;

  /// The task running.
  final BlockingTask task;

  /// What the task does, as its action's name: `Fix States`.
  final String title;

  @override
  State<BlockingTaskDialog> createState() => _BlockingTaskDialogState();

  /// Runs [run] with the app blocked by the dialog, over [context], titled
  /// [title], at [step] first; returns what [run] returns, the dialog gone
  /// however [run] ends. Without [context] mounted, [run] runs unblocked.
  static Future<T> run<T>(
    BuildContext context, {
    required String title,
    required String step,
    required Future<T> Function(BlockingTask task) run,
  }) async {
    if (!context.mounted) return run(BlockingTask(step));
    final read = ProviderScope.containerOf(context, listen: false).read;
    // Read before the task writes a file
    final baseline = readQualityBaseline(read);
    // Its saves rerun the analyses once, as its outcome shows or it ends
    final task = BlockingTask(
      step,
      onWorkEnded: read(savesHoldProvider.notifier).hold(),
    );
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          BlockingTaskDialog(title: title, task: task, baseline: baseline),
    );
    unawaited(navigator.push(route));
    try {
      return await run(task);
    } finally {
      // Dialogs the task opened may be above
      if (route.isActive) navigator.removeRoute(route);
      task.dispose();
    }
  }

  /// Runs [run] as [BlockingTaskDialog.run] does, then shows the outcome
  /// it returns in the dialog, in place of the progress, with Close, never
  /// as a message bar; returns that outcome once the user closed the
  /// dialog. A null outcome, the user declining the task, closes it at
  /// once. [onOutcome] gets a non-null outcome as soon as [run] returns
  /// it, before it shows, such as to read again what the task changed.
  static Future<ActionOutcome?> runToOutcome(
    BuildContext context, {
    required String title,
    required String step,
    required Future<ActionOutcome?> Function(BlockingTask task) run,
    void Function(ActionOutcome outcome)? onOutcome,
  }) {
    final isBlocking = context.mounted;
    return BlockingTaskDialog.run(
      context,
      title: title,
      step: step,
      run: (task) async {
        final outcome = await run(task);
        if (outcome == null) return null;
        onOutcome?.call(outcome);
        if (isBlocking) await task.end(outcome);
        return outcome;
      },
    );
  }

  /// Asks [task] to stop after its current step, telling so until it
  /// does, and declines its pending confirmation if any: Cancel, in this
  /// dialog and in every dialog running a [BlockingTask] alike.
  static void stop(BlockingTask task) => task
    ..cancel()
    ..answer(confirmed: false)
    ..report(cancellingStep);
}

class _BlockingTaskDialogState extends State<BlockingTaskDialog> {
  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    return PopScope(
      canPop: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([task.question, task.outcome]),
        builder: (_ /*context*/, _) => _buildDialog(),
      ),
    );
  }

  /// The task's confirmation, then its progress, then its outcome.
  Widget _buildDialog() {
    final task = widget.task;
    final question = task.question.value;
    if (task.outcome.value case final outcome?) {
      return AppDialog(
        title: Text(widget.title),
        scrollable: false,
        content: TaskOutcomeView(outcome, baseline: widget.baseline),
        actions: [
          PrimaryButton(label: AppStrings.close, onPressed: task.close),
        ],
      );
    }
    return AppDialog(
      title: Text(widget.title),
      scrollable: false,
      content: question == null
          ? BlockingTaskProgress(task)
          : DialogQuestion(question.message),
      actions: [
        SecondaryButton(
          label: AppStrings.cancel,
          onPressed: task.isCancelled ? null : _cancel,
        ),
        if (question != null)
          PrimaryButton(
            label: question.confirmLabel,
            onPressed: () => task.answer(confirmed: true),
          ),
      ],
    );
  }

  /// Asks the task to stop, telling so until it does; declines its
  /// pending confirmation.
  void _cancel() {
    BlockingTaskDialog.stop(widget.task);
    setState(() {});
  }
}
