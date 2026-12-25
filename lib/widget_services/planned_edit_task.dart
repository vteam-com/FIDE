import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

/// A task changing the project's files from a card or a view, such as
/// a word's Rename or Ignore in Coverage: run in its [BlockingTaskDialog], then
/// the analysis it changes read again and its outcome shown in the
/// dialog, with Close.
abstract final class PlannedEditTask {
  /// Runs [run] with the app blocked by its dialog, over [context], titled
  /// [title], at [step] first ([AppStrings.planning] unless given), then reads [refreshed] again and shows the
  /// outcome [run] returns in the dialog, with Close; a null outcome, the
  /// user declining the task, closes it at once.
  static Future<void> run(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    String step = AppStrings.planning,
    required ProviderOrFamily refreshed,
    required Future<ActionOutcome?> Function(BlockingTask task) run,
  }) async {
    await BlockingTaskDialog.runToOutcome(
      context,
      title: title,
      step: step,
      run: run,
      onOutcome: (_) => ref.invalidate(refreshed),
    );
  }
}
