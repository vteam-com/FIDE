import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [PlannedEdits] writing through the editor's open
/// documents.
final plannedEditsProvider = Provider<PlannedEdits>(
  (ref) => PlannedEdits(ref.read(projectEditorProvider).applyEdits),
);

/// Writes what a [BlockingTask] plans to change in the project's files
/// through [ApplyEdits], so the open documents' unsaved edits are saved
/// before it plans and no tab loses them, and tells how it went.
class PlannedEdits {
  /// Creates the writer of planned edits through [_applyEdits].
  const PlannedEdits(this._applyEdits);

  /// The outcome of a task that planned nothing to write.
  static const String nothingChanged = 'Nothing was changed';

  final ApplyEdits _applyEdits;

  /// Writes the files [plan] returns, text by absolute path, unless
  /// [task], when there is one, was cancelled meanwhile, which writes
  /// nothing. The outcome is
  /// a success saying [done] of the files written, information saying
  /// [unchanged] (else [nothingChanged]) when [plan] returned none, or that
  /// the task was cancelled, or the failure [plan] or the write threw.
  Future<ActionOutcome> apply(
    Future<Map<String, String>> Function() plan, {
    BlockingTask? task,
    required String Function(Map<String, String> written) done,
    String Function()? unchanged,
  }) async {
    try {
      final written = await _applyEdits(() async {
        final planned = await plan();
        // Thrown, not empty: nothing planned is written
        task?.cancelToken.throwIfCancelled();
        if (planned.isNotEmpty) {
          task?.report('Writing ${planned.length.count(AppStrings.fileNoun)}…');
        }
        return planned;
      });
      return written.isEmpty
          ? ActionOutcome.info(unchanged?.call() ?? nothingChanged)
          : ActionOutcome.success(done(written));
    } on AiCancelledException {
      return const ActionOutcome.info(AnalyzerFixController.cancelledMessage);
    } on Object catch (error) {
      return ActionOutcome.failure(ReadableError.describe(error));
    }
  }
}
