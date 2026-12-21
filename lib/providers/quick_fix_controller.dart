import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/arb_translation.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/string_review.dart';
import 'package:fide/providers/action_guard.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/arb_translator.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:fide/services/source_writer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells the user [message], in [tone]'s meaning, such as a fix's outcome;
/// completes once told, which for a blocked fix's outcome shown in its
/// dialog is once the user closed it.
typedef QuickFixNotice = FutureOr<void> Function(
  String message,
  StatusTone tone,
);

/// Runs [run], a fix titled [title], with the app blocked meanwhile,
/// showing the step its [BlockingTask] is at and letting the user cancel
/// it: what the dialog blocking the app does.
typedef QuickFixBlocker = Future<QuickFixOutcome?> Function(
  String title,
  Future<QuickFixOutcome?> Function(BlockingTask task) run,
);

/// Provides the [QuickFixController] the issue rows run quick fixes with.
final quickFixControllerProvider = Provider<QuickFixController>(
  (ref) => QuickFixController(
    projectPath: () => ref.read(currentProjectPathProvider),
    runner: ref.watch(quickFixRunnerProvider),
    chat: ref.watch(aiChatProvider.notifier),
    requests: ref.watch(aiRequestsProvider),
    documents: ref.watch(openDocumentsProvider.notifier),
    translator: ref.read(arbTranslatorProvider),
    writer: () => ref.read(sourceWriterProvider),
  ),
);

/// Runs the quick fixes the user picks on the open project: confirms
/// them, runs a fix asking the model as a task in the AI panel, reloads
/// the files they write, which re-analyzes the project, and reports the
/// outcome. The caller only provides the dialogs and messages.
class QuickFixController {
  /// Creates the controller running fixes with [_runner] on the project
  /// [_projectPath] gives, showing those asking the model in [_chat] and
  /// sending the strings no fix can rewrite through [_requests] and
  /// translating one key with [_translator], writing a finding's own fix
  /// with the writer [_writer] gives; the files a fix writes are reloaded
  /// in [_documents], which re-analyzes the project.
  QuickFixController({
    required this._projectPath,
    required this._runner,
    required this._chat,
    required this._requests,
    required this._documents,
    required this._translator,
    required this._writer,
  });

  /// Label of the action reviewing hardcoded strings.
  static const String reviewStringsLabel = QualityStrings.reviewStrings;

  /// Tells a fix asking the model that the AI is busy.
  static const String _aiBusy = QualityStrings.theAiIsBusyWait;

  final AiChatNotifier _chat;

  final OpenDocumentsNotifier _documents;

  final String? Function() _projectPath;

  final AiRequests _requests;

  final QuickFixRunner _runner;

  final ArbTranslator _translator;

  final SourceWriter? Function() _writer;

  /// Applies [fix] to the open project once the user confirms it through
  /// [confirm], telling [notify] the outcome; a fix asking the model runs
  /// as a task in the AI panel, with its progress, any other with the app
  /// blocked by [block], showing its steps, while it changes the files.
  /// Does nothing without a project.
  Future<void> apply(
    QuickFix fix, {
    required QuickFixConfirmation confirm,
    required QuickFixNotice notify,
    QuickFixBlocker? block,
  }) => _run(fix, confirm: confirm, notify: notify, block: block);

  /// Makes [fix], one finding's own fix, in the open project: formatted,
  /// checked to compile, written, the files written reloaded, which
  /// re-analyzes the project; the outcome says what it did, or why it
  /// changed nothing. Null without a project.
  Future<ActionOutcome?> fixFinding(SourceFix fix) async {
    final projectPath = _projectPath();
    final writer = _writer();
    if (projectPath == null || writer == null) return null;
    return ActionGuard.run(AppStrings.applyTheFix, () async {
      final written = await writer.writeFix(projectPath, fix, fix.label);
      await _documents.reloadWritten(written);
      return ActionOutcome.success(fix.done ?? fix.label);
    });
  }

  /// Has [choose] show the open project's hardcoded strings grouped by
  /// role and applies the fix the user picks, or has the AI rewrite the
  /// strings no fix can; [confirm], [notify] and [block] as for [apply]. Does
  /// nothing without a project.
  Future<void> reviewStrings({
    required Future<StringReviewChoice?> Function(StringReview review) choose,
    required QuickFixConfirmation confirm,
    required QuickFixNotice notify,
    QuickFixBlocker? block,
  }) async {
    final projectPath = _projectPath();
    if (projectPath == null) return;
    notify('$reviewStringsLabel…', StatusTone.info);
    final StringReview review;
    try {
      review = await _runner.reviewStrings(projectPath);
    } catch (e) {
      notify(
        '$reviewStringsLabel: ${ReadableError.describe(e)}',
        StatusTone.error,
      );
      return;
    }
    final choice = await choose(review);
    if (choice == null) return;
    final fix = choice.fix;
    if (fix == null) {
      _requests.ask(review.aiRequest(choice.strings));
      return;
    }
    await _run(
      fix.quickFix,
      confirm: confirm,
      notify: notify,
      block: block,
      rewrite: (_, _) => _runner.applyStrings(review, fix, choice.strings),
    );
  }

  /// Translates [translations], the keys and languages the user picked,
  /// as [QuickFix.translateKeys] does every key: a task in the AI panel,
  /// which its Stop cancels, once the AI is free; [notify] says when it
  /// isn't. Does nothing without a project.
  Future<void> translate(
    List<ArbTranslation> translations, {
    required QuickFixNotice notify,
  }) => _run(
    QuickFix.translateKeys,
    // The keys and languages the user picked: nothing to confirm
    confirm: (_, _) async => true,
    notify: notify,
    rewrite: (projectPath, cancel) async {
      final result = await _translator.apply(
        projectPath,
        translations,
        onProgress: (step) => _showStep(step, cancel),
        cancel: cancel,
      );
      return (summary: result.summary, changedFiles: result.changedFiles);
    },
  );

  /// Runs [fix], or [rewrite] of the project with the task's cancel token
  /// when given, as [apply] says.
  Future<void> _run(
    QuickFix fix, {
    required QuickFixConfirmation confirm,
    required QuickFixNotice notify,
    QuickFixBlocker? block,
    Future<QuickFixOutcome> Function(String projectPath, AiCancelToken cancel)?
    rewrite,
  }) async {
    final projectPath = _projectPath();
    if (projectPath == null) return;
    if (fix.usesAi && _chat.isBusy) {
      notify(_aiBusy, StatusTone.error);
      return;
    }

    // A fix asking the model runs as a task in the AI panel once confirmed,
    // which the panel's Stop button cancels
    final cancel = AiCancelToken();
    // The id of the task holding the AI panel's chat, once it does
    int? task;
    // Has the fix hold the chat, unless it needs none; false when another
    // reply or task took it meanwhile, such as while the user confirmed
    bool showInChat() {
      if (!fix.usesAi || task != null) return true;
      task = _chat.beginTask(fix.label, cancel: cancel);
      if (task == null) {
        notify(_aiBusy, StatusTone.error);
        return false;
      }
      _requests.showPanel();
      return true;
    }

    // A fix without the model changes files at once: the app blocks
    final blocker = fix.usesAi ? null : block;
    if (!fix.usesAi && blocker == null) {
      notify('${fix.label}…', StatusTone.info);
    }
    // A rewrite runs unasked: the user picked what it rewrites
    if (rewrite != null && !showInChat()) return;
    Future<QuickFixOutcome?> runFix(
      void Function(String) onProgress,
      AiCancelToken cancel, {
      QuickFixConfirmation? ask,
      BlockingTask? task,
    }) =>
        rewrite?.call(projectPath, cancel) ??
        _runner.run(
          projectPath,
          fix,
          confirm: (fix, message) async {
            // Claimed once confirmed: the AI may have started meanwhile
            return await (ask ?? confirm)(fix, message) && showInChat();
          },
          onProgress: onProgress,
          cancel: cancel,
          onFileStart: task?.startFile,
          onFilesDone: task?.finishFiles,
        );
    // Whether the user cancelled the blocked fix, which isn't a success
    var cancelled = false;
    // Reports [outcome]: in the chat holding the fix, else through
    // [notify], which for a blocked fix ends its dialog with it
    Future<void> finish(QuickFixOutcome outcome) async {
      await _documents.reloadWritten(outcome.changedFiles);
      final inChat = task;
      if (inChat != null) {
        _chat.endTask(inChat, outcome.summary);
      } else {
        // A fix that wrote nothing found nothing to do: no success
        await notify(
          outcome.summary,
          cancelled || outcome.changedFiles.isEmpty
              ? StatusTone.info
              : StatusTone.success,
        );
      }
    }

    // Runs [attempt] and reports how it ended, while a blocked fix's
    // dialog is still up, so it shows there
    Future<QuickFixOutcome?> settle(
      Future<QuickFixOutcome?> Function() attempt,
    ) async {
      try {
        final outcome = await attempt();
        if (outcome != null) await finish(outcome);
        return outcome;
      } catch (e) {
        final inChat = task;
        if (inChat != null) {
          _chat.endTask(
            inChat,
            '${AppStrings.errorPrefix}${ReadableError.describe(e)}',
          );
        } else {
          await notify(
            '${fix.label}: ${ReadableError.describe(e)}',
            StatusTone.error,
          );
        }
        return null;
      }
    }

    if (blocker == null) {
      await settle(() => runFix((step) => _showStep(step, cancel), cancel));
    } else {
      await blocker(
        fix.label,
        (blocked) => settle(() async {
          // Confirmed in the blocking dialog itself, not one over it
          final outcome = await runFix(
            blocked.report,
            blocked.cancelToken,
            ask: (fix, message) =>
                blocked.confirm(message, confirmLabel: fix.label),
            task: blocked,
          );
          cancelled = blocked.isCancelled;
          return outcome;
        }),
      );
    }
  }

  /// Shows [step] of a task in the AI panel's chat, unless the task was
  /// stopped through [cancel], as Stop and switching projects do.
  void _showStep(String step, AiCancelToken cancel) {
    if (!cancel.isCancelled) _chat.addReply(step, isProgress: true);
  }
}
