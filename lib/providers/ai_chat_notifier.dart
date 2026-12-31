import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/ai_chat.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/code_edit_agent_factory.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/coverage_fix_runner.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/saves_hold.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/ai_request_router.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/debouncer.dart';
import 'package:fide/services/generations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The AI panel's conversation, which outlives the panel: hiding it or
/// switching tabs keeps the messages, and a pending reply or task still
/// lands in the chat. Switching projects stops its pending reply or task
/// and empties it ([AiChatNotifier.reset]), so it never edits the old
/// project nor answers in the new one's chat.
final aiChatProvider = NotifierProvider<AiChatNotifier, AiChat>(
  AiChatNotifier.new,
);

/// Runs the AI panel's conversation: sends prompts for the selected
/// action through an [AiRequestRouter], which decides who answers and
/// what they are sent, shows tasks such as Translate with AI, and stops
/// whatever is pending.
///
/// Each reply or task holds the chat from its start ([send], [beginTask])
/// to its end under an id; a newer one, [cancel] or [reset] supersedes it,
/// so its late outcome changes nothing.
class AiChatNotifier extends Notifier<AiChat> {
  /// Starts an empty conversation, emptied again when the project changes;
  /// built once, as rebuilding it would drop the pending reply or task.
  @override
  AiChat build() {
    ref.listen(openProjectPath, (previous, next) {
      if (previous != next) reset();
    });
    listenSelf((_, chat) => _holdSaves(busy: chat.isBusy));
    ref.onDispose(() {
      _cancelToken?.cancel();
      _draftThrottle.cancel();
      _holdSaves(busy: false);
    });
    return const AiChat();
  }

  /// Ends the hold on the work saves start taken while a reply or task is
  /// pending; null while none is.
  void Function()? _releaseSaves;

  /// Holds back the work saves start while a reply or task is pending
  /// ([busy]), which every way it ends (its reply, a failure, Stop, a
  /// project switch) ends: the files an AI task writes, step after step,
  /// then rerun the project's analyses once, never competing with the
  /// local model for the CPU meanwhile.
  void _holdSaves({required bool busy}) {
    if (busy == (_releaseSaves != null)) return;
    if (busy) {
      _releaseSaves = ref.read(savesHoldProvider.notifier).hold();
    } else {
      _releaseSaves?.call();
      _releaseSaves = null;
    }
  }

  /// Decides who answers each prompt and what they are sent, from the
  /// services as they are now: read when used, as they change with the
  /// project and the model picked, which must not rebuild the chat.
  AiRequestRouter get _router {
    CodeEditAgentFactory agents() => ref.read(codeEditAgentFactoryProvider);
    return AiRequestRouter(
      model: ref.read(chatModelProvider),
      makeAgent:
          (
            projectPath,
            cancel, {
            required checksWithBuild,
            required onStep,
            required onText,
          }) => agents().create(
            projectPath,
            cancel,
            checksWithBuild: checksWithBuild,
            onStep: onStep,
            onText: onText,
          ),
      catalog: (projectPath) => agents().catalog(projectPath),
      assistant: ref.read(aiAssistantProvider),
      review: ref.read(codeReviewProvider),
      latest: ref.read(savedCodeMetricsProvider),
      reader: ref.read(fileContentReaderProvider),
      projectPath: () => ref.read(currentProjectPathProvider),
      selectedFile: () => ref.read(selectedFileProvider),
      buildErrors: () => ref.read(lastBuildErrorsProvider),
      buildFailure: () => ref.read(lastBuildFailureProvider),
      coverageTest: _writeCoverageTest,
    );
  }

  /// Writes a test for the coverage gap [request] names, else the largest,
  /// telling each step to [onStep], stopped by [cancel]; returns how it
  /// went, or that the coverage must be measured first.
  Future<String> _writeCoverageTest(
    String request, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    final report = await ref.read(coverageProvider.future);
    final runner = ref.read(coverageFixRunnerProvider);
    if (report == null || !report.hasReport || runner == null) {
      return TestStrings.measureCoverageFirst;
    }
    final outcome = await runner.writeTest(
      report,
      report.gapsToTest(request),
      onStep: onStep,
      cancel: cancel,
    );
    ref.invalidate(coverageProvider);
    return outcome.message;
  }

  /// Stops the pending reply or task's model requests, if any.
  AiCancelToken? _cancelToken;

  /// The reply streaming in, shown at most every
  /// [AppDuration.outputLogPublish].
  String _draft = '';

  /// Shows [_draft] at most every [AppDuration.outputLogPublish].
  final Throttle _draftThrottle = Throttle(AppDuration.outputLogPublish);

  /// The id of the reply or task holding the chat, or of the last one;
  /// bumped by each start, [cancel] and [reset], so a superseded one's
  /// late outcome is dropped.
  final Generations _requests = Generations();

  /// Whether a reply or task is pending.
  bool get isBusy => state.isBusy;

  /// Every tool FIDE may offer the model, for the AI panel to list.
  SkillCatalog get tools => _router.tools;

  /// Adds a model message showing [content], in place of the reply
  /// streaming in; [isProgress] keeps it out of the history sent to the
  /// model.
  void addReply(String content, {bool isProgress = false}) {
    _clearDraft();
    _add(
      ChatMessage(
        content: content,
        isUser: false,
        isProgress: isProgress,
        timestamp: DateTime.now(),
      ),
    );
  }

  /// Shows a task named [label], such as a quick fix, as the user's
  /// request and marks the chat busy until [endTask] with the id returned;
  /// [cancel] stops its model requests. Returns null, starting nothing,
  /// while a reply or task is pending: checked and claimed at once, so two
  /// tasks never share the chat.
  int? beginTask(String label, {AiCancelToken? cancel}) {
    final id = _claim(cancel);
    if (id != null) {
      _add(
        ChatMessage(content: label, isUser: true, timestamp: DateTime.now()),
      );
    }
    return id;
  }

  /// Stops the pending reply or task: aborts its model requests and the
  /// agent's edits, and frees the input for the next prompt. Other
  /// features' model requests, such as a commit message, go on.
  void cancel() {
    if (!state.isBusy) return;
    _release();
    addReply(AppStrings.stopped, isProgress: true);
  }

  /// Ends the task [beginTask] started as [id] with its outcome, [reply];
  /// ignored once the task was stopped or superseded.
  void endTask(int id, String reply) {
    if (!_holds(id)) return;
    _cancelToken = null;
    addReply(reply);
    state = state.copyWith(isBusy: false);
  }

  /// Makes [action] the one new prompts use.
  void selectAction(AiAction action) => state = state.copyWith(action: action);

  /// Empties the conversation, stopping a pending reply or task first, so
  /// the next prompt starts with no earlier messages for the model.
  void clear() {
    cancel();
    _clearDraft();
    state = state.copyWith(messages: const [], isBusy: false);
  }

  /// Stops the pending reply or task, without saying so, and empties the
  /// conversation, keeping the action selected: what switching projects
  /// does, so nothing of the old project lands in the new one's chat.
  void reset() {
    _release();
    _clearDraft();
    state = AiChat(action: state.action);
  }

  /// Gets the model ready to answer, so the next prompt doesn't wait for a
  /// local model to load.
  Future<void> warmUp() => _router.warmUp();

  /// Sends [text] for the selected action, or [action] when given, and
  /// shows the reply; ignored while a reply is pending.
  ///
  /// Actions that [AiAction.editsFiles] change the open project's files
  /// themselves, with the earlier chat as context; Ask AI only when the
  /// prompt asks for a change ([PromptIntent.asksForChange]), answering
  /// any other prompt while reading, not changing, the code. With no
  /// project open, or a model that can't call tools, they only suggest
  /// changes. After a review the chat switches to Ask AI, so the next
  /// message, like "fix 1", acts on the review.
  Future<void> send(String text, {AiAction? action}) async {
    if (state.isBusy) return;
    final selected = action ?? state.action;
    final router = _router;
    if (text.isEmpty && !router.canSendEmpty(selected)) return;

    final cancel = AiCancelToken();
    final requestId = _claim(cancel);
    if (requestId == null) return;
    _add(
      ChatMessage(
        content: text.isEmpty ? selected.label : text,
        isUser: true,
        timestamp: DateTime.now(),
      ),
    );
    state = state.copyWith(action: selected);

    try {
      final response = await router.respond(
        selected,
        text,
        messages: state.messages,
        cancel: cancel,
        say: (line, {isProgress = false}) {
          if (_holds(requestId)) addReply(line, isProgress: isProgress);
        },
        onText: (reply) {
          if (_holds(requestId)) _showDraft(reply);
        },
      );
      if (response == null || !_holds(requestId)) return;
      addReply(response.trim().isEmpty ? AiStrings.aiNoSuggestion : response);
      if (selected.isReview) _switchToAsk();
    } on Exception catch (e) {
      if (_holds(requestId)) {
        addReply('${AppStrings.errorPrefix}${ReadableError.describe(e)}');
      }
    } finally {
      if (_holds(requestId)) {
        _cancelToken = null;
        _clearDraft();
        state = state.copyWith(isBusy: false);
      }
    }
  }

  /// Marks the chat busy for a new reply or task, stopped by [cancel], and
  /// returns its id; null while one is pending.
  int? _claim(AiCancelToken? cancel) {
    if (state.isBusy) return null;
    _cancelToken = cancel;
    state = state.copyWith(isBusy: true);
    return _requests.start();
  }

  /// Whether the reply or task started as [id] still holds the chat.
  bool _holds(int id) => ref.mounted && state.isBusy && _requests.holds(id);

  /// Stops the pending reply or task, if any: cancels its model requests
  /// and supersedes its id, freeing the chat.
  void _release() {
    _cancelToken?.cancel();
    _cancelToken = null;
    _requests.supersede();
    state = state.copyWith(isBusy: false);
  }

  /// Switches the chat to Ask AI after a review, so the next message,
  /// like "fix 1", acts on it.
  void _switchToAsk() {
    state = state.copyWith(action: AiAction.ask);
    addReply(
      AiStrings.switchedToAskLabelSayWhatTo(AiAction.ask.label),
      isProgress: true,
    );
  }

  /// Appends [message].
  void _add(ChatMessage message) =>
      state = state.copyWith(messages: [...state.messages, message]);

  /// Shows no reply streaming in.
  void _clearDraft() {
    _draftThrottle.cancel();
    _draft = '';
    if (state.draft.isNotEmpty) state = state.copyWith(draft: '');
  }

  /// Shows [text] as the reply streaming in, at most every
  /// [AppDuration.outputLogPublish], so a fast model doesn't rebuild the
  /// panel for each word.
  void _showDraft(String text) {
    _draft = text;
    _draftThrottle.run(() {
      if (ref.mounted) state = state.copyWith(draft: _draft);
    });
  }
}
