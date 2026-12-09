import 'package:fide/models/action_outcome.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/widgets/blocking_task_dialog.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

/// A task changing the project's files from a card or a view, such as
/// Fix Word or Ignore in Coverage: run in its [BlockingTaskDialog], then
/// the analysis it changes read again and its outcome told.
abstract final class PlannedEditTask {
  /// Runs [run] with the app blocked by its dialog, over [context], titled
  /// [title], at [step] first, then reads [refreshed] again and tells the
  /// outcome [run] returns; a null outcome, the user declining the task,
  /// tells nothing.
  static Future<void> run(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String step,
    required ProviderOrFamily refreshed,
    required Future<ActionOutcome?> Function(BlockingTask task) run,
  }) async {
    final outcome = await BlockingTaskDialog.run<ActionOutcome?>(
      context,
      title: title,
      step: step,
      run: run,
    );
    if (outcome == null) return;
    ref.invalidate(refreshed);
    if (context.mounted) MessageBox.showOutcome(context, outcome);
  }
}
