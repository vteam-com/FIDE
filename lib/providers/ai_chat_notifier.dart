import 'dart:async';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/ai_chat.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/model_message.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/code_edit_agent_factory.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/ai_assistant.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/code_review.dart';
import 'package:fide/services/debouncer.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:path/path.dart' as p;

/// The AI panel's conversation, which outlives the panel: hiding it or
/// switching tabs keeps the messages, and a pending reply or task still
/// lands in the chat.
final aiChatProvider = StateNotifierProvider<AiChatNotifier, AiChat>(
  (ref) => AiChatNotifier(
    model: ref.watch(chatModelProvider),
    agents: ref.watch(codeEditAgentFactoryProvider),
    assistant: ref.watch(aiAssistantProvider),
    review: ref.watch(codeReviewProvider),
    latest: ref.watch(savedCodeMetricsProvider),
    reader: ref.watch(fileContentReaderProvider),
    projectPath: () => ref.read(currentProjectPathProvider),
    selectedFile: () => ref.read(selectedFileProvider),
    buildErrors: () => ref.read(lastBuildErrorsProvider),
  ),
);

/// Runs the AI panel's conversation: sends prompts for the selected
/// action, lets the agent edit files, shows tasks such as Translate with
/// AI, and stops whatever is pending.
class AiChatNotifier extends StateNotifier<AiChat> {
  /// Creates an empty conversation.
  ///
  /// Prompts go to [_model], through [_assistant] for suggestions and
  /// reviews (analyzed with [_review], unless [_latest] has an analysis
  /// of the current files) or through an agent from [_agents] that edits
  /// the project [_projectPath] gives, when the model can call tools;
  /// [_buildErrors] gives the last build's errors, [_selectedFile] the
  /// file open in the editor, read with [_reader].
  AiChatNotifier({
    required this._model,
    required this._agents,
    required this._assistant,
    required this._review,
    required this._reader,
    required this._projectPath,
    required this._selectedFile,
    required this._buildErrors,
    this._latest,
  }) : super(const AiChat());

  /// The overview's analysis of the project's current files, reused by
  /// the reviews analyzing with the same settings.
  final LatestCodeMetrics? _latest;

  /// Makes the agents editing or reading the project.
  final CodeEditAgentFactory _agents;

  final AiAssistant _assistant;

  final String Function() _buildErrors;

  /// Stops the pending reply or task's model requests, if any.
  AiCancelToken? _cancelToken;

  /// The reply streaming in, shown at most every
  /// [AppDuration.outputLogPublish].
  String _draft = '';

  /// Shows [_draft] at most every [AppDuration.outputLogPublish].
  final Throttle _draftThrottle = Throttle(AppDuration.outputLogPublish);

  final ChatModel _model;

  final String? Function() _projectPath;

  final FileContentReader _reader;

  /// Bumped per request and by [cancel], so a stopped request's late
  /// reply is dropped.
  int _requestId = 0;

  final CodeReview _review;

  final FileSystemItem? Function() _selectedFile;

  /// Whether a reply or task is pending.
  bool get isBusy => state.isBusy;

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
  /// request and marks the chat busy until [endTask]; [cancel] stops its
  /// model requests.
  void beginTask(String label, {AiCancelToken? cancel}) {
    _requestId++;
    _cancelToken = cancel;
    _add(ChatMessage(content: label, isUser: true, timestamp: DateTime.now()));
    state = state.copyWith(isBusy: true);
  }

  /// Stops the pending reply or task: aborts its model requests and the
  /// agent's edits, and frees the input for the next prompt. Other
  /// features' model requests, such as a commit message, go on.
  void cancel() {
    if (!state.isBusy) return;
    _cancelToken?.cancel();
    _cancelToken = null;
    _requestId++;
    state = state.copyWith(isBusy: false);
    addReply('⏹ Stopped.', isProgress: true);
  }

  @override
  void dispose() {
    _draftThrottle.cancel();
    super.dispose();
  }

  /// Ends the task [beginTask] started with its outcome, [reply].
  void endTask(String reply) {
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

  /// Gets the model ready to answer, so the next prompt doesn't wait for a
  /// local model to load.
  Future<void> warmUp() => _model.warmUp();

  /// Sends [text] for the selected action, or [action] when given, and
  /// shows the reply; ignored while a reply is pending.
  ///
  /// Actions that [AiAction.editsFiles] change the open project's files
  /// themselves, with the earlier chat as context; Ask AI only when the
  /// prompt asks for a change ([PromptIntent.asksForChange]), answering
  /// any other prompt while reading, not changing, the code. With no
  /// project open, or a model that can't call tools, they only suggest
  /// changes. After a
  /// review the chat switches to Ask AI, so the next message, like "fix
  /// 1", acts on the review.
  Future<void> send(String text, {AiAction? action}) async {
    if (state.isBusy) return;
    final selected = action ?? state.action;
    if (text.isEmpty && !_canSendEmpty(selected)) return;

    final requestId = ++_requestId;
    bool isStopped() => requestId != _requestId;
    final cancel = _cancelToken = AiCancelToken();
    _add(
      ChatMessage(
        content: text.isEmpty ? selected.label : text,
        isUser: true,
        timestamp: DateTime.now(),
      ),
    );
    state = state.copyWith(action: selected, isBusy: true);

    try {
      final response = await _respond(selected, text, cancel);
      if (response == null || isStopped()) return;
      addReply(response.trim().isEmpty ? 'No suggestion available' : response);
      if (selected.isReview) _switchToAsk();
    } catch (e) {
      if (!isStopped()) addReply('Error: ${ReadableError.describe(e)}');
    } finally {
      if (!isStopped()) {
        _cancelToken = null;
        _clearDraft();
        state = state.copyWith(isBusy: false);
      }
    }
  }

  /// Whether [action] needs no prompt: one sending build errors, when the
  /// last build left some, or a review, which sends fcheck's findings.
  bool _canSendEmpty(AiAction action) =>
      (action.context == AiContext.buildErrors && _buildErrors().isNotEmpty) ||
      action.isReview;

  /// The reply to [text] for [action], stopped by [cancel]: from the agent
  /// when the action edits files and the model can call tools, else from
  /// the assistant; null when there is nothing to send it about, already
  /// said in the chat.
  Future<String?> _respond(
    AiAction action,
    String text,
    AiCancelToken cancel,
  ) async {
    final projectPath = _projectPath();
    if (action.isReview && projectPath == null) {
      addReply('Open a project to review it.');
      return null;
    }
    // Ask AI edits only prompts asking for a change, as code reads them:
    // a local model given editing tools edits files even for "2+2="
    final asksForChange =
        action.editsFiles &&
        (!action.editsOnlyWhenAsked || PromptIntent.asksForChange(text));
    if (projectPath != null && action.editsFiles && _model.supportsTools) {
      return _runAgent(action, text, projectPath, cancel);
    }
    // Models without tool calling can only suggest changes
    if (asksForChange && projectPath != null) {
      addReply(
        "${_model.name} can't call tools, so it can only suggest changes. "
        'Pick one of the models under the prompt to let it edit files.',
        isProgress: true,
      );
    }
    return _assistant.respond(
      action,
      text,
      await _context(action.context, projectPath),
      cancel: cancel,
      onText: _showDraft,
    );
  }

  /// The agent's reply to [text] for [action] on the project at
  /// [projectPath]: fixing the build when the action sends build errors,
  /// editing when the prompt asks for a change, else answering while
  /// reading the code.
  Future<String> _runAgent(
    AiAction action,
    String text,
    String projectPath,
    AiCancelToken cancel,
  ) {
    final fixesBuild = action.context == AiContext.buildErrors;
    final agent = _editAgent(projectPath, cancel, checksWithBuild: fixesBuild);
    if (fixesBuild) return agent.fixBuild(_buildErrors(), text);
    if (!action.editsOnlyWhenAsked || PromptIntent.asksForChange(text)) {
      return agent.edit(_withSelectedFile(text, projectPath), _history());
    }
    // A question names the open file only when it points at it
    return agent.answer(
      PromptIntent.refersToOpenFile(text)
          ? _withSelectedFile(text, projectPath)
          : text,
      _history(),
    );
  }

  /// Switches the chat to Ask AI after a review, so the next message,
  /// like "fix 1", acts on it.
  void _switchToAsk() {
    state = state.copyWith(action: AiAction.ask);
    addReply(
      'Switched to ${AiAction.ask.label}: say what to fix, e.g. '
      '"fix 1 and 3", and the changes are made in the files.',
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
      if (mounted) state = state.copyWith(draft: _draft);
    });
  }

  /// Every tool FIDE may offer the model, as the agent offers them, for
  /// the AI panel to list; built, never run, so it needs no project.
  SkillCatalog get tools => _agents.catalog(_projectPath() ?? '');

  /// An agent that edits the project at [projectPath], reporting its steps
  /// and its replies as they stream in the chat; see
  /// [CodeEditAgentFactory.create].
  CodeEditAgent _editAgent(
    String projectPath,
    AiCancelToken cancel, {
    required bool checksWithBuild,
  }) => _agents.create(
    projectPath,
    cancel,
    checksWithBuild: checksWithBuild,
    onStep: (step) => addReply(step, isProgress: true),
    onText: _showDraft,
  );

  /// The chat before the latest user message, without progress lines, as
  /// `role`/`content` messages: at most the last
  /// [AppMetric.aiChatHistoryMessages], the latest kept first, until
  /// [AppMetric.aiHistoryChars] are spent, the one that overflows cut;
  /// starting with the user's, as models expect.
  List<Map<String, String>> _history() {
    final messages = state.messages;
    final earlier = messages
        .take(messages.length - 1)
        .where((message) => !message.isProgress);
    final kept = <({bool isUser, String content})>[];
    var room = AppMetric.aiHistoryChars;
    for (final message in earlier.toList().reversed.take(
      AppMetric.aiChatHistoryMessages,
    )) {
      if (room <= 0) break;
      final content = message.content.truncated(room);
      room -= content.length;
      kept.insert(0, (isUser: message.isUser, content: content));
    }
    final start = kept.indexWhere((message) => message.isUser);
    return [
      if (start >= 0)
        for (final message in kept.skip(start))
          ModelMessage.of(
            message.isUser ? ModelMessage.userRole : ModelMessage.assistantRole,
            message.content,
          ),
    ];
  }

  /// What [context] sends the model for the project at [projectPath],
  /// which a review needs.
  Future<String> _context(AiContext context, String? projectPath) async =>
      switch (context) {
        AiContext.selectedFile => await _selectedFileContext(),
        AiContext.buildErrors => _buildErrors().truncated(
          AppMetric.aiContextPreviewChars,
        ),
        AiContext.duplicates => await _reviewFindings(
          projectPath!,
          const ReviewFindings().duplicates,
          nearDuplicates: true,
        ),
        AiContext.design => await _reviewFindings(
          projectPath!,
          const ReviewFindings().design,
        ),
      };

  /// fcheck's findings for the project at [projectPath], written by
  /// [write] with the code they point to; [nearDuplicates] also finds code
  /// that was copied and has since drifted.
  Future<String> _reviewFindings(
    String projectPath,
    Future<String> Function(fcheck.ProjectMetrics) write, {
    bool nearDuplicates = false,
  }) async {
    addReply('🔍 Analyzing the project with fcheck…', isProgress: true);
    // Near duplicates need their own settings; the others reuse the
    // overview's analysis while no file changed since
    final latest = nearDuplicates ? null : await _latest?.call(projectPath);
    return write(
      latest ??
          await _review.analyze(projectPath, nearDuplicates: nearDuplicates),
    );
  }

  /// Content of the file open in the editor for the model, empty when
  /// none is.
  Future<String> _selectedFileContext() async {
    final file = _selectedFile();
    if (file == null) return '';
    try {
      return (await _reader.read(file.path))
          .truncated(AppMetric.aiContextPreviewChars);
    } catch (_) {
      return 'Could not read file content';
    }
  }

  /// [text] with the path of the file open in the editor, relative to
  /// [projectPath], so "this file" in the request can be resolved.
  String _withSelectedFile(String text, String projectPath) {
    final file = _selectedFile();
    if (file == null) return text;
    return '$text\n\n(The file open in the editor is '
        '${p.relative(file.path, from: projectPath)}.)';
  }
}
