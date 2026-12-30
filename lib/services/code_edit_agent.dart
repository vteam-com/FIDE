import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/source/line_info.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/agent_message.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/code_declaration_kind.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/file_changed_exception.dart';
import 'package:fide/models/file_dependencies.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/finding_kind.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/git_changes.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/model_message.dart';
import 'package:fide/models/project_command.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_declaration.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/test_run_outcome.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/models/tool_call.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:fide/services/declaration_finder.dart';
import 'package:fide/services/declaration_rename.dart';
import 'package:fide/services/declaration_uses.dart';
import 'package:fide/services/import_graph_reader.dart';
import 'package:fide/services/package_usage_analyzer.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

part 'code_edit_agent.agent_file_tools.dart';
part 'code_edit_agent.agent_insights.dart';
part 'code_edit_agent.agent_skills.dart';
part 'code_edit_agent.agent_task.dart';
part 'code_edit_agent.ai_skill.dart';
part 'code_edit_agent.code_edit_hooks.dart';
part 'code_edit_agent.context_budget.dart';
part 'code_edit_agent.reply_checks.dart';
part 'code_edit_agent.skill_result.dart';

/// Changes a project's code by letting the model read and edit its files
/// through [skills]: fixing a broken build ([fixBuild]) or carrying out a
/// request from the chat ([edit]), checking its work for errors; or
/// answers a question, reading the code without changing it ([answer]).
///
/// Every path a skill touches goes through [files], which keeps it inside
/// the project. The conversation stays within the model's
/// [ChatModel.contextBudget], which a local model needs to stay fast.
class CodeEditAgent {
  static final Logger _logger = Logger('CodeEditAgent');

  final ChatModel _model;

  /// Whether a skill that changes the project succeeded since [edit]
  /// started.
  bool _wroteFiles = false;

  /// Appended to an edit's reply when no file changed, whatever it claims.
  static const String noFileChangedNote = 'No file was changed.';

  /// Ends an answer the model gave once stopped, as it covers only what
  /// it read: asked for a typo, MiMo wrote "I checked every file in the
  /// project" after reading 7 of 267.
  static const String _partialAnswerNote =
      '(Note: the AI ran out of steps before reading every file, so this '
      'may miss other problems.)';

  /// Stops the agent's model requests and skills; see [cancel].
  final AiCancelToken _cancelToken;

  /// The project files the model may list, search, read and edit.
  final ProjectFileStore files;

  /// What the agent calls as it works.
  final CodeEditHooks hooks;

  /// What the agent's tools do to [files].
  late final AgentFileTools tools = AgentFileTools(files, hooks);

  /// The tools the agent offers the model.
  late final AgentSkills skills = AgentSkills(tools, hooks);

  /// Keeps each conversation within the model's context.
  late final ContextBudget _budget = ContextBudget(_model.contextBudget);

  /// Creates an agent that talks to [_model] and edits [files], stopped by
  /// [cancelToken] as well as by [cancel].
  CodeEditAgent(
    this._model, {
    required this.files,
    required this.hooks,
    AiCancelToken? cancelToken,
  }) : _cancelToken = cancelToken ?? AiCancelToken();

  /// Root of the project the model may read and edit.
  String get projectPath => files.root;

  /// Stops the agent: aborts its model request in flight and runs no
  /// further skill or request, so [edit] or [fixBuild] throws an
  /// [AiCancelledException]. A skill already running finishes first.
  /// Other features' requests are unaffected.
  void cancel() => _cancelToken.cancel();

  /// Answers the user's [question], with the earlier chat [history] for
  /// context, reading the project's code
  /// when the question is about it, and never changing it: the model gets
  /// no tool that writes, builds or runs a fix.
  ///
  /// Throws an [AiServiceException] when the model can't be reached, and
  /// an [AiCancelledException] after [cancel].
  Future<String> answer(String question, List<ChatMessage> history) async {
    tools.restrictSearch(question);
    try {
      return _checkedAnswer(await _run(_answerTask(question, history)));
    } finally {
      tools.unrestrictSearch();
    }
  }

  /// The task answering [question] after [history], reading the code.
  AgentTask _answerTask(String question, List<ChatMessage> history) =>
      AgentTask(
        system: AiStrings.aiAnswerSystem,
        conversation: [
          ...history.map(AgentMessage.of),
          AgentMessage.user(question),
        ],
        stoppedMessage:
            'Stopped after ${AppMetric.aiMaxAnswerRounds} steps without an '
            'answer; ask a narrower question.',
        skills: skills.of(edits: false, request: question),
        maxRounds: AppMetric.aiMaxAnswerRounds,
        maxTokens: AppMetric.aiAnswerMaxTokens,
        // A local model can keep reading, or read one file again and
        // again, after it found the answer
        // Only a question asking for every match can miss some
        notesPartialAnswer: PromptIntent.asksForAll(question),
        lastAsk: AiStrings.aiOutOfSteps,
      );

  /// [reply], the model's answer, unless it is a loop, a plan or
  /// reasoning out loud, saying how many files it read.
  String _checkedAnswer(String reply) {
    if (ReplyChecks.isLooping(reply)) {
      return AiStrings.aiRepeatedNoAnswer;
    }
    if (ReplyChecks.isUnfinished(reply) || ReplyChecks.thinksAloud(reply)) {
      return AiStrings.aiStoppedNoAnswer;
    }
    final read = tools.filesRead.length;
    if (read == 0) return reply;
    return '$reply\n\n(Read ${read.count(AppStrings.fileNoun)} to answer.)';
  }

  /// Carries out the user's [request] on the project, with the earlier
  /// chat [history] for context, and returns
  /// the model's summary of what it changed. FIDE's whole-project fixes
  /// are offered only when the request names their subject
  /// ([QuickFix.isNamedIn]).
  ///
  /// Throws an [AiServiceException] when the model can't be reached, and
  /// an [AiCancelledException] after [cancel].
  Future<String> edit(String request, List<ChatMessage> history) async {
    _wroteFiles = false;
    if (await _renamedByCode(request) case final renamed?) return renamed;
    if (await _platformByCode(request) case final changed?) return changed;
    final reply = await _run(_editTask(request, history));
    // The model's summary can claim changes it never made: say so
    return _wroteFiles ? reply : '$reply\n\n$noFileChangedNote';
  }

  /// What renaming the declaration [request] names did, when it asks
  /// only for that ([PromptIntent.plainRename]) and code made the rename,
  /// with no model round: the rename_symbol step the model would call,
  /// seconds sooner. Null, the model taking over, for any other request,
  /// or a rename code can't make, such as a name declared in several
  /// files or none.
  Future<String?> _renamedByCode(String request) async {
    final rename = PromptIntent.plainRename(request);
    if (rename == null || hooks.renameSymbol == null) return null;
    final outcome = await _runSkill(
      skills.of(edits: true, request: request),
      AgentSkills.renameSymbolName,
      {
        DataKeys.name: rename.name,
        DataKeys.newName: rename.newName,
        DataKeys.path: ?rename.path,
      },
    );
    if (outcome.failed) {
      _logger.info('Left the rename $rename to the model: ${outcome.text}');
      return null;
    }
    _wroteFiles = true;
    return outcome.text;
  }

  /// How adding or removing the platform [request] names went, when it asks
  /// only for that ([PromptIntent.plainPlatformRequest]), with no model
  /// round. A refusal, such as of a platform holding files Git has no copy
  /// of, is the answer too: no model does better by hand. Null, the model
  /// taking over, for any other request.
  Future<String?> _platformByCode(String request) async {
    final asked = PromptIntent.plainPlatformRequest(request);
    if (asked == null) return null;
    final change = asked.adds ? hooks.addPlatform : hooks.removePlatform;
    if (change == null) return null;
    final outcome = await _runSkill(
      skills.of(edits: true, request: request),
      asked.adds ? AgentSkills.addPlatformName : AgentSkills.removePlatformName,
      {DataKeys.platform: asked.platform.name},
    );
    _wroteFiles = !outcome.failed;
    return outcome.failed
        ? '${outcome.text}\n\n$noFileChangedNote'
        : outcome.text;
  }

  /// The task carrying out [request] after [history], editing the files.
  AgentTask _editTask(String request, List<ChatMessage> history) {
    final fixes = [
      for (final fix in QuickFix.values)
        if (fix.isNamedIn(request)) fix,
    ];
    final offered = skills.of(edits: true, fixes: fixes, request: request);
    bool offers(String name) => offered.any((skill) => skill.name == name);
    return AgentTask(
      system:
          'You are a Flutter/Dart developer working on this project with the '
          'tools you are given. Make the change the user asks for in the '
          'files yourself: never reply with code for the user to apply.'
          '${offers(AgentSkills.renameSymbolName) ? ' To rename a class, method, field or variable, call ${AgentSkills.renameSymbolName} at once, with no search nor read: it renames every use and checks the build. Never rename with replace_in_file.' : ''}'
          ' Use search to find code, read each file before you change it, '
          'prefer replace_in_file, keep to the code style around it, '
          'change nothing the request doesn\'t ask for, then call '
          'check_build and fix any errors you caused. Reply with a short '
          'summary naming each file you changed. Paths are relative to the '
          'project root.'
          '${offers(AgentSkills.renameName) ? ' Rename or move a file with ${AgentSkills.renameName}, which updates the imports naming it.' : ''}'
          '${offers(AgentSkills.quickFixName) ? ' For ${fixes.map((fix) => fix.label).join(', ')}, call ${AgentSkills.quickFixName} first, then edit by hand only what it left.' : ''}',
      conversation: [
        ...history.map(AgentMessage.of),
        AgentMessage.user(request),
      ],
      stoppedMessage:
          'Stopped after ${AppMetric.aiMaxToolRounds} steps; the change may '
          'be incomplete.',
      skills: offered,
      maxTokens: AppMetric.aiEditMaxTokens,
    );
  }

  /// Asks the model to fix the build that failed with [errors], with the
  /// user's [notes], and returns its closing summary; a thinking model
  /// reasons before each step, as tracing errors to their cause needs it.
  ///
  /// Throws an [AiServiceException] when the model can't be reached, and
  /// an [AiCancelledException] after [cancel].
  Future<String> fixBuild(String errors, String notes) {
    // The errors alone, without the tool's stack trace and warnings, and
    // where they lie when no Dart file shows them
    final failure = BuildFailure.read(errors, projectPath: projectPath);
    return _run(_fixBuildTask(failure, notes));
  }

  /// The task fixing the build that failed with [failure], with the
  /// user's [notes].
  AgentTask _fixBuildTask(BuildFailure failure, String notes) => AgentTask(
    system: AiStrings.aiFixBuildSystem,
    conversation: [
      AgentMessage.user(
        'Build errors:\n'
        '${failure.errors.truncated(AppMetric.aiBuildErrorChars)}\n\n'
        '${failure.whereNote}$notes',
      ),
    ],
    stoppedMessage:
        'Stopped after ${AppMetric.aiMaxToolRounds} steps without a '
        'passing build.',
    skills: skills.of(edits: true),
    think: true,
    maxTokens: AppMetric.aiEditMaxTokens,
  );

  /// Runs the tool loop of [task]: sends its system prompt and
  /// conversation to the model with its skills, runs those it calls, and
  /// returns its first reply that calls none (a question's, when empty,
  /// asked for once more, offered no tool), or the task's stopped
  /// message after its rounds or a call repeated
  /// [AppMetric.aiMaxRepeatedCalls] times. Stopped so, the model is asked
  /// the task's last ask, when it has one, offered no tool: its reply,
  /// unless it says nothing, comes back instead of the stop. Every round
  /// counts against the task's rounds, one of repeated calls too, as it
  /// always has: the benchmark timings were measured so.
  Future<String> _run(AgentTask task) async {
    final skills = task.skills;
    final tools = [for (final skill in skills) skill.toTool()];
    final messages = [AgentMessage.system(task.system), ...task.conversation];
    // Results of the calls since the project last changed, by call, so a
    // local model repeating one, as it can in a loop, gets told instead
    final unchanged = <String, String>{};
    var repeats = 0;
    var stopped = task.stoppedMessage;
    var rounds = 0;
    rounds:
    while (rounds < task.maxRounds) {
      rounds++;
      _cancelToken.throwIfCancelled();
      // Dropped outputs may be read again, once more, without repeating
      if (_budget.fit(messages, tools)) unchanged.clear();
      final reply = await _chat(messages, tools, task);
      messages.add(reply);
      // A reply of malformed calls only is answered by none: the model
      // gets another round, which counts, so the loop still ends
      if (!reply.callsTools) {
        // gemma4 ended 1 run in 3 on an empty reply after its tool's
        // result, asked how much of a package the project uses: a
        // question is asked once more, offered no tool
        if (reply.content.trim().isNotEmpty || task.lastAsk == null) {
          return reply.content;
        }
        return await _replyWithoutTools(
              messages,
              AiStrings.aiEmptyReply,
              task,
            ) ??
            AiStrings.aiStoppedNoAnswer;
      }
      for (final call in reply.calls) {
        _cancelToken.throwIfCancelled();
        final name = call.name;
        final arguments = call.arguments;
        final skill = skills.where((s) => s.name == name).firstOrNull;
        final key = skill?.callKey(arguments);
        final earlier = unchanged[key];
        final String result;
        if (earlier != null) {
          _reportStep(skills, name, arguments);
          if (++repeats >= AppMetric.aiMaxRepeatedCalls) {
            messages.add(_toolResult(call, earlier));
            stopped =
                'Stopped: the model kept calling $name with nothing '
                'changed in between; the change may be incomplete.';
            break rounds;
          }
          result =
              '$earlier\n\n(Same result as your earlier $name call: '
              'nothing changed since. Act on it instead of calling it '
              'again, or reply with your summary.)';
        } else {
          final outcome = await _runSkill(skills, name, arguments);
          result = outcome.text;
          if (skill != null && key != null) {
            if (skill.changesProject) {
              if (!outcome.failed) _wroteFiles = true;
              unchanged.clear();
            } else {
              unchanged[key] = result;
            }
          }
        }
        messages.add(_toolResult(call, result));
      }
    }
    final lastAsk = task.lastAsk;
    if (lastAsk == null) return stopped;
    final reply = await _replyWithoutTools(messages, lastAsk, task);
    if (reply == null) return stopped;
    return task.notesPartialAnswer ? '$reply\n\n$_partialAnswerNote' : reply;
  }

  /// The model's reply to [messages], offered [tools], thinking and
  /// capped as [task] says; the messages become Ollama's format here.
  Future<AgentMessage> _chat(
    List<AgentMessage> messages,
    List<Map<String, dynamic>> tools,
    AgentTask task,
  ) async => AgentMessage.reply(
    await _model.chat(
      [for (final message in messages) message.toJson()],
      tools,
      think: task.think,
      cancel: _cancelToken,
      onText: hooks.onText,
      maxTokens: task.maxTokens,
    ),
  );

  /// The message answering [call] with [result].
  static AgentMessage _toolResult(ToolCall call, String result) =>
      AgentMessage.toolResult(
        toolName: call.name,
        content: result,
        toolCallId: call.id,
      );

  /// The text of the model's reply to [messages] then [ask], offered no
  /// tool, as an answer from what it read: a call it still writes is left
  /// out, as none is run, and a reply that is only a call is asked for
  /// again, saying so; null when no text is left.
  Future<String?> _replyWithoutTools(
    List<AgentMessage> messages,
    String ask,
    AgentTask task,
  ) async {
    Future<AgentMessage> reply(String ask) {
      _cancelToken.throwIfCancelled();
      final asked = [...messages, AgentMessage.user(ask)];
      _budget.fit(asked, const []);
      return _chat(asked, const [], task);
    }

    final first = await reply(ask);
    var text = first.content.trim();
    // Offered no tool, MiMo wrote a bare call in 2 runs of 6; the same
    // request writes the same call
    if (text.isEmpty && first.callsTools) {
      text = (await reply(
        '$ask Your last reply was a tool call, which can\'t run any '
        'more: write your answer as text.',
      )).content.trim();
    }
    return text.isEmpty ? null : text;
  }

  /// Runs the one of [skills] called [name], reporting it to
  /// [CodeEditHooks.onStep]; failures, such as a tool the model wasn't
  /// given, come back as a failed result whose text tells the model, so
  /// it can correct itself.
  Future<SkillResult> _runSkill(
    List<AiSkill> skills,
    String name,
    Map<String, dynamic> arguments,
  ) async {
    _reportStep(skills, name, arguments);
    final skill = skills.where((s) => s.name == name).firstOrNull;
    if (skill == null) return SkillResult.failure('unknown tool $name');
    try {
      return SkillResult(await skill.run(arguments));
    } on FormatException catch (e) {
      return SkillResult.failure(e.message);
    } on FileSystemException catch (e) {
      return SkillResult.failure('${e.message} ${e.path ?? ''}');
    } on StateError catch (e) {
      return SkillResult.failure(e.message);
    } on FileChangedException catch (e) {
      return SkillResult.failure(e.message);
    }
  }

  /// Reports the call of the skill [name] with [arguments] to
  /// [CodeEditHooks.onStep], as one line starting with the skill's icon
  /// and naming what it works on.
  void _reportStep(
    List<AiSkill> skills,
    String name,
    Map<String, dynamic> arguments,
  ) {
    final icon =
        skills.where((skill) => skill.name == name).firstOrNull?.icon ??
        AiSkill.unknownIcon;
    final subject =
        arguments[DataKeys.name] ??
        arguments[DataKeys.path] ??
        arguments['text'] ??
        arguments[DataKeys.kind] ??
        arguments[DataKeys.word] ??
        arguments[DataKeys.platform] ??
        arguments['changes'] ??
        arguments['command'];
    final to =
        arguments[DataKeys.newPath] ??
        arguments[DataKeys.newName] ??
        arguments[DataKeys.correction];
    hooks.onStep(
      subject == null
          ? '$icon $name'
          : '$icon $name $subject${to == null ? '' : ' → $to'}',
    );
  }
}
