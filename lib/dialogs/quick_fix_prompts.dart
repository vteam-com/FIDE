import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/quick_fix_controller.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks the user to confirm a quick fix in a dialog over [context], its
/// button marked [AppIcon.ai] when the fix asks the model, as every AI
/// button is; false once [context] is gone.
QuickFixConfirmation confirmQuickFixOver(BuildContext context) =>
    (fix, message) async =>
        context.mounted &&
        await MessageBox.confirm(
          context,
          title: fix.label,
          message: message,
          confirmLabel: fix.label,
          destructive: false,
          icon: fix.usesAi ? AppIcon.ai : null,
        );

/// Tells the user how a quick fix run over a context goes: [block] blocks
/// the app with a [BlockingTaskDialog] while the fix changes the project's
/// files, and [notify] ends that dialog with the fix's outcome, in place
/// of its progress, with Close, never as a message bar; a message coming
/// while no dialog is up, such as the AI being busy, shows as a bar.
class QuickFixReporter {
  /// Creates the reporter showing over [_context].
  QuickFixReporter(this._context);

  final BuildContext _context;

  /// The task of the dialog blocking the app; null while none is up.
  BlockingTask? _open;

  /// Shows [message] in [tone]: as the open dialog's outcome, completing
  /// once the user closed it, else as a message bar while the context is
  /// there.
  Future<void> notify(String message, StatusTone tone) async {
    final open = _open;
    if (open != null) return open.end(ActionOutcome.toned(message, tone));
    if (_context.mounted) MessageBox.show(_context, message, tone);
  }

  /// Runs [run], a fix titled [title], with the app blocked by a dialog
  /// showing the step it is at and letting the user cancel it.
  Future<QuickFixOutcome?> block(
    String title,
    Future<QuickFixOutcome?> Function(BlockingTask task) run,
  ) {
    // Unmounted, the fix runs unblocked: no dialog to end
    final blocking = _context.mounted;
    return BlockingTaskDialog.run(
      _context,
      title: title,
      step: QuickFixRunner.analyzingStep,
      run: (task) async {
        if (blocking) _open = task;
        try {
          return await run(task);
        } finally {
          _open = null;
        }
      },
    );
  }
}

/// Applies [fix] to the open project, confirmed unless the user's pick
/// already [confirmed] it, blocking the app and told about over
/// [context], wherever a button offers it: an issue's quick fixes, the
/// Packages view's Upgrade Packages, a locale just added.
void applyQuickFix(
  BuildContext context,
  WidgetRef ref,
  QuickFix fix, {
  bool confirmed = false,
}) {
  final reporter = QuickFixReporter(context);
  ref
      .read(quickFixControllerProvider)
      .apply(
        fix,
        confirm: confirmed
            ? (_, _) async => true
            : confirmQuickFixOver(context),
        notify: reporter.notify,
        block: reporter.block,
      );
}

/// Makes [finding]'s own fix in the open project, wherever a button
/// offers it outside its issue's dialog (the Info tab, the caret's light
/// bulb): the app blocked by a [BlockingTaskDialog] over [context], asking
/// to confirm it first, then showing its outcome; nothing for a finding
/// code can't fix alone.
Future<void> applyFindingFix(
  BuildContext context,
  WidgetRef ref,
  QualityFinding finding,
) async {
  final fix = finding.fix;
  if (fix == null) return;
  await BlockingTaskDialog.runToOutcome(
    context,
    title: fix.label,
    step: QualityStrings.applyingTheFix,
    run: (task) async {
      if (!await task.confirm(finding.text, confirmLabel: fix.label)) {
        return null;
      }
      return ref.read(quickFixControllerProvider).fixFinding(fix);
    },
  );
}
