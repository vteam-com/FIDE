import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/ai_assistant.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/code_review.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/prompt_quotes.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:logging/logging.dart';

/// Makes an agent editing the project at `projectPath`, stopped by
/// `cancel`, reporting each step to `onStep` and its replies as they
/// stream in to `onText`; with `checksWithBuild`, it checks its work with
/// a build.
typedef AgentMaker = CodeEditAgent Function(
  String projectPath,
  AiCancelToken cancel, {
  required bool checksWithBuild,
  required void Function(String step) onStep,
  required ReplyText onText,
});

/// Writes a test for the code the [request] to improve coverage names,
/// else for the largest coverage gap, telling each step to `onStep`,
/// stopped by `cancel`; returns how it went.
typedef CoverageTestMaker = Future<String> Function(
  String request, {
  required void Function(String step) onStep,
  required AiCancelToken cancel,
});

/// Shows a line in the chat: a reply, or with `isProgress` a step left
/// out of the history sent to the model.
typedef ChatNote = void Function(String text, {bool isProgress});

/// Answers the AI panel's prompts, deciding in code who answers: the
/// agent editing the project when the action edits files and the prompt
/// asks for a change ([PromptIntent.asksForChange]), the agent reading
/// the code for any other prompt on a project, else the assistant, which
/// only suggests. It builds what each is sent: the chat history, within
/// [AppMetric.aiHistoryChars], the file open in the editor, the build
/// errors, or fcheck's findings for a review.
class AiRequestRouter {
  /// Creates the router of prompts to [_model]: through [_assistant] for
  /// suggestions and reviews (analyzed with [_review], unless [_latest]
  /// has an analysis of the current files) or through an agent
  /// [_makeAgent] makes, editing the project [_projectPath] gives, when
  /// the model can call tools; [_catalog] lists every tool the agents may
  /// offer, [_buildErrors] gives the last build's errors and
  /// [_buildFailure] what code read of them, [_selectedFile] the file open
  /// in the editor, read with [_reader]; [_coverageTest] writes the test
  /// a request to improve coverage asks for.
  AiRequestRouter({
    required this._model,
    required this._makeAgent,
    required this._catalog,
    required this._assistant,
    required this._review,
    required this._reader,
    required this._projectPath,
    required this._selectedFile,
    required this._buildErrors,
    required this._buildFailure,
    required this._coverageTest,
    this._latest,
  });

  static final Logger _logger = Logger('AiRequestRouter');

  final ChatModel _model;

  final AgentMaker _makeAgent;

  final SkillCatalog Function(String projectPath) _catalog;

  final AiAssistant _assistant;

  final CodeReview _review;

  final FileContentReader _reader;

  final String? Function() _projectPath;

  final FileSystemItem? Function() _selectedFile;

  final String Function() _buildErrors;

  final BuildFailure Function() _buildFailure;

  final CoverageTestMaker _coverageTest;

  /// The overview's analysis of the project's current files, reused by
  /// the reviews analyzing with the same settings.
  final LatestCodeMetrics? _latest;

  /// Every tool FIDE may offer the model, as the agent offers them, for
  /// the AI panel to list; built, never run, so it needs no project.
  SkillCatalog get tools => _catalog(_projectPath() ?? '');

  /// Whether [action] needs no prompt: one sending build errors, when the
  /// last build left some, or a review, which sends fcheck's findings.
  bool canSendEmpty(AiAction action) =>
      (action.context == AiContext.buildErrors && _buildErrors().isNotEmpty) ||
      action.isReview;

  /// Gets the model ready to answer, so the next prompt doesn't wait for a
  /// local model to load.
  Future<void> warmUp() => _model.warmUp();

  /// The reply to [text] for [action], after the chat [messages] before
  /// it, stopped by [cancel]: from the agent when the action edits files
  /// and the model can call tools, else from the assistant; null when
  /// there is nothing to send it about, already told to [say], which also
  /// gets the steps. [onText] gets the reply as it streams in.
  Future<String?> respond(
    AiAction action,
    String text, {
    required List<ChatMessage> messages,
    required AiCancelToken cancel,
    required ChatNote say,
    required ReplyText onText,
  }) async {
    final projectPath = _projectPath();
    if (action.isReview && projectPath == null) {
      say(AiStrings.openAProjectToReview);
      return null;
    }
    // Ask AI edits only prompts asking for a change, as code reads them:
    // a local model given editing tools edits files even for "2+2="
    final asksForChange =
        action.editsFiles &&
        (!action.editsOnlyWhenAsked || PromptIntent.asksForChange(text));
    final fixesBuild = action.context == AiContext.buildErrors;
    if (fixesBuild && projectPath != null) {
      // A cause no code change fixes, and code does, needs no model round
      final failure = _buildFailure();
      if (failure.cause case final cause?
          when failure.isFixedByCodeOn(failure.platform)) {
        return AiStrings.aiBuildFixedByCode(cause.reason, cause.fixLabel);
      }
    }
    if (projectPath != null &&
        asksForChange &&
        !fixesBuild &&
        PromptIntent.asksToCover(text)) {
      return _coverageTest(
        text,
        onStep: (step) => say(step, isProgress: true),
        cancel: cancel,
      );
    }
    if (projectPath != null && action.editsFiles && _model.supportsTools) {
      final agent = _makeAgent(
        projectPath,
        cancel,
        checksWithBuild: fixesBuild,
        onStep: (step) => say(step, isProgress: true),
        onText: onText,
      );
      if (fixesBuild) return agent.fixBuild(_buildErrors(), text);
      final history = historyOf(messages);
      // The code it quotes, as the editor's Ask AI does, goes with it
      final quoted = await PromptQuotes.withCode(
        text,
        projectPath,
        _reader.read,
      );
      if (asksForChange) {
        return agent.edit(_withSelectedFile(quoted, projectPath), history);
      }
      // A question names the open file only when it points at it
      return agent.answer(
        PromptIntent.refersToOpenFile(text)
            ? _withSelectedFile(quoted, projectPath)
            : quoted,
        history,
      );
    }
    // Models without tool calling can only suggest changes
    if (asksForChange && projectPath != null) {
      say('${_model.name}${AiStrings.aiCannotCallTools}', isProgress: true);
    }
    return _assistant.respond(
      action,
      text,
      await _context(action.context, projectPath, say),
      cancel: cancel,
      onText: onText,
    );
  }

  /// The chat [messages] before the latest, the user's prompt, without
  /// progress lines: at most the last [AppMetric.aiChatHistoryMessages],
  /// the latest kept first, until [AppMetric.aiHistoryChars] are spent,
  /// the one that overflows cut; starting with the user's, as models
  /// expect.
  static List<ChatMessage> historyOf(List<ChatMessage> messages) {
    final earlier = messages
        .take(messages.length - 1)
        .where((message) => !message.isProgress);
    final kept = <ChatMessage>[];
    var room = AppMetric.aiHistoryChars;
    for (final message in earlier.toList().reversed.take(
      AppMetric.aiChatHistoryMessages,
    )) {
      if (room <= 0) break;
      final content = message.content.truncated(room);
      room -= content.length;
      kept.insert(0, ChatMessage(content: content, isUser: message.isUser));
    }
    final start = kept.indexWhere((message) => message.isUser);
    return start < 0 ? const [] : kept.sublist(start);
  }

  /// What [context] sends the model for the project at [projectPath],
  /// which a review needs, telling [say] it analyzes.
  Future<String> _context(
    AiContext context,
    String? projectPath,
    ChatNote say,
  ) async => switch (context) {
    AiContext.selectedFile => await _selectedFileContext(),
    AiContext.buildErrors => _buildErrors().truncated(
      AppMetric.aiContextPreviewChars,
    ),
    AiContext.duplicates => await _reviewFindings(
      projectPath!,
      const ReviewFindings().duplicates,
      say,
      nearDuplicates: true,
    ),
    AiContext.design => await _reviewFindings(
      projectPath!,
      const ReviewFindings().design,
      say,
    ),
  };

  /// fcheck's findings for the project at [projectPath], written by
  /// [write] with the code they point to, telling [say] it analyzes;
  /// [nearDuplicates] also finds code that was copied and has since
  /// drifted.
  Future<String> _reviewFindings(
    String projectPath,
    Future<String> Function(fcheck.ProjectMetrics) write,
    ChatNote say, {
    bool nearDuplicates = false,
  }) async {
    say(AiStrings.aiAnalyzingProject, isProgress: true);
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
    } on IOException catch (e) {
      _logger.warning('Could not read ${file.path}', e);
    } on FormatException catch (e) {
      _logger.warning('Could not decode ${file.path}', e);
    }
    return 'Could not read file content';
  }

  /// [text] with the path of the file open in the editor, relative to
  /// [projectPath], so "this file" in the request can be resolved.
  String _withSelectedFile(String text, String projectPath) {
    final file = _selectedFile();
    if (file == null) return text;
    return '$text\n\n(The file open in the editor is '
        '${ProjectPaths(projectPath).relativeOf(file.path)}.)';
  }
}
