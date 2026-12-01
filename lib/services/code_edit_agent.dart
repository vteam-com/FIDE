import 'dart:convert';
import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/model_message.dart';
import 'package:fide/models/project_command.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:path/path.dart' as p;

part 'code_edit_agent.agent_file_tools.dart';
part 'code_edit_agent.agent_skills.dart';
part 'code_edit_agent.agent_task.dart';
part 'code_edit_agent.ai_skill.dart';
part 'code_edit_agent.code_edit_hooks.dart';
part 'code_edit_agent.context_budget.dart';
part 'code_edit_agent.reply_checks.dart';

/// Changes a project's code by letting the model read and edit its files
/// through [skills]: fixing a broken build ([fixBuild]) or carrying out a
/// request from the chat ([edit]), checking its work for errors; or
/// answers a question, reading the code without changing it ([answer]).
///
/// Every path a skill touches goes through [files], which keeps it inside
/// the project. The conversation stays within the model's
/// [ChatModel.contextBudget], which a local model needs to stay fast.
class CodeEditAgent {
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

  /// Answers the user's [question], with the earlier chat [history]
  /// (`role`/`content` messages) for context, reading the project's code
  /// when the question is about it, and never changing it: the model gets
  /// no tool that writes, builds or runs a fix.
  ///
  /// Throws an [AiServiceException] when the model can't be reached, and
  /// an [AiCancelledException] after [cancel].
  Future<String> answer(
    String question,
    List<Map<String, String>> history,
  ) async {
    tools.restrictSearch(question);
    try {
      return _checkedAnswer(await _run(_answerTask(question, history)));
    } finally {
      tools.unrestrictSearch();
    }
  }

  /// The task answering [question] after [history], reading the code.
  AgentTask _answerTask(String question, List<Map<String, String>> history) =>
      AgentTask(
        system:
            'You are a Flutter/Dart expert answering questions. Answer '
            'directly and concisely. Only when the question is about this '
            'project\'s code, look it up first with the tools you are given, '
            'which read it; never change files. For a question about the '
            'whole project, list its folders first, then search for words '
            'taken from the question or from the names you listed, never '
            'words you guess. Finish with the answer itself, never a plan or '
            'what you will do next. State only what you checked in the '
            'files, and never think aloud or correct yourself in the answer. '
            'Earlier messages may be out of date: before saying what the '
            'project contains, look it up with the tools, and never report '
            'changes made in earlier turns as if they were made now. Paths '
            'are relative to the project root.',
        conversation: [...history, ModelMessage.user(question)],
        stoppedMessage:
            'Stopped after ${AppMetric.aiMaxAnswerRounds} steps without an '
            'answer; ask a narrower question.',
        skills: skills.of(edits: false),
        maxRounds: AppMetric.aiMaxAnswerRounds,
        maxTokens: AppMetric.aiAnswerMaxTokens,
        // A local model can keep reading, or read one file again and
        // again, after it found the answer
        // Only a question asking for every match can miss some
        notesPartialAnswer: PromptIntent.asksForAll(question),
        lastAsk:
            'You are out of steps: answer the question now from the files '
            'you have read. Call no more tools, and claim nothing about '
            'files you did not read.',
      );

  /// [reply], the model's answer, unless it is a loop, a plan or
  /// reasoning out loud, saying how many files it read.
  String _checkedAnswer(String reply) {
    if (ReplyChecks.isLooping(reply)) {
      return 'No answer: the AI repeated itself. Ask again, or narrow the '
          'question.';
    }
    if (ReplyChecks.isUnfinished(reply) || ReplyChecks.thinksAloud(reply)) {
      return 'No answer: the AI stopped before finding one. Ask again, or '
          'narrow the question.';
    }
    final read = tools.filesRead.length;
    if (read == 0) return reply;
    return '$reply\n\n(Read $read ${read == 1 ? 'file' : 'files'} to answer.)';
  }

  /// Carries out the user's [request] on the project, with the earlier
  /// chat [history] (`role`/`content` messages) for context, and returns
  /// the model's summary of what it changed. FIDE's whole-project fixes
  /// are offered only when the request names their subject
  /// ([QuickFix.isNamedIn]).
  ///
  /// Throws an [AiServiceException] when the model can't be reached, and
  /// an [AiCancelledException] after [cancel].
  Future<String> edit(String request, List<Map<String, String>> history) async {
    _wroteFiles = false;
    final reply = await _run(_editTask(request, history));
    // The model's summary can claim changes it never made: say so
    return _wroteFiles ? reply : '$reply\n\n$noFileChangedNote';
  }

  /// The task carrying out [request] after [history], editing the files.
  AgentTask _editTask(String request, List<Map<String, String>> history) {
    final fixes = [
      for (final fix in QuickFix.values)
        if (fix.isNamedIn(request)) fix,
    ];
    final offered = skills.of(edits: true, fixes: fixes);
    bool offers(String name) => offered.any((skill) => skill.name == name);
    return AgentTask(
      system:
          'You are a Flutter/Dart developer working on this project with the '
          'tools you are given. Make the change the user asks for in the '
          'files yourself: never reply with code for the user to apply. '
          'Use search to find code, read each file before you change it, '
          'prefer replace_in_file, keep to the code style around it, '
          'change nothing the request doesn\'t ask for, then call '
          'check_build and fix any errors you caused. Reply with a short '
          'summary naming each file you changed. Paths are relative to the '
          'project root.'
          '${offers(AgentSkills.renameName) ? ' Rename or move a file with ${AgentSkills.renameName}, which updates the imports naming it.' : ''}'
          '${offers(AgentSkills.quickFixName) ? ' For ${fixes.map((fix) => fix.label).join(', ')}, call ${AgentSkills.quickFixName} first, then edit by hand only what it left.' : ''}',
      conversation: [...history, ModelMessage.user(request)],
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
  Future<String> fixBuild(String errors, String notes) => _run(
    AgentTask(
      system:
          'You fix broken Flutter/Dart builds by editing the project with '
          'the tools you are given. Read each file before you change it, '
          'make the smallest change that fixes the root cause, then call '
          'check_build. Repeat until the build succeeds, then reply with '
          'a short summary of what you changed. Paths are relative to the '
          'project root.',
      conversation: [
        ModelMessage.user(
          'Build errors:\n'
          '${errors.truncated(AppMetric.aiBuildErrorChars)}\n\n$notes',
        ),
      ],
      stoppedMessage:
          'Stopped after ${AppMetric.aiMaxToolRounds} steps without a '
          'passing build.',
      skills: skills.of(edits: true),
      think: true,
      maxTokens: AppMetric.aiEditMaxTokens,
    ),
  );

  /// Runs the tool loop of [task]: sends its system prompt and
  /// conversation to the model with its skills, runs those it calls, and
  /// returns its first reply that calls none, or the task's stopped
  /// message after its rounds or a call repeated
  /// [AppMetric.aiMaxRepeatedCalls] times. Stopped so, the model is asked
  /// the task's last ask, when it has one, offered no tool: its reply,
  /// unless it says nothing, comes back instead of the stop.
  Future<String> _run(AgentTask task) async {
    final skills = task.skills;
    final tools = [for (final skill in skills) skill.toTool()];
    final messages = <Map<String, dynamic>>[
      ModelMessage.of(ModelMessage.systemRole, task.system),
      ...task.conversation,
    ];
    // Results of the calls since the project last changed, by call, so a
    // local model repeating one, as it can in a loop, gets told instead
    final unchanged = <String, String>{};
    var repeats = 0;
    var stopped = task.stoppedMessage;
    rounds:
    for (var round = 0; round < task.maxRounds; round++) {
      _cancelToken.throwIfCancelled();
      // Whether this round read or changed anything new; a round of only
      // repeated calls doesn't count against maxRounds, as those are
      // capped by AppMetric.aiMaxRepeatedCalls
      var fresh = false;
      // Dropped outputs may be read again, once more, without repeating
      if (_budget.fit(messages, tools)) unchanged.clear();
      final reply = await _chat(messages, tools, task);
      messages.add(reply);
      final calls = reply[ModelMessage.toolCallsKey];
      if (calls is! List || calls.isEmpty) {
        return reply[ModelMessage.contentKey]?.toString() ?? '';
      }
      for (final call in calls) {
        _cancelToken.throwIfCancelled();
        final function = call is Map ? call[ModelMessage.functionKey] : null;
        // A malformed call counts as a round, so the loop still ends
        fresh = true;
        if (function is! Map) continue;
        final name = function[ModelMessage.nameKey]?.toString() ?? '';
        final given = function[ModelMessage.argumentsKey];
        final arguments = given is Map<String, dynamic>
            ? given
            : const <String, dynamic>{};
        final skill = skills.where((s) => s.name == name).firstOrNull;
        final key = skill?.callKey(arguments);
        final earlier = unchanged[key];
        final String result;
        if (earlier != null) {
          _reportStep(skills, name, arguments);
          if (++repeats >= AppMetric.aiMaxRepeatedCalls) {
            messages.add(_toolResult(call, name, earlier));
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
          fresh = true;
          result = await _runSkill(skills, name, arguments);
          if (skill != null && key != null) {
            if (skill.changesProject) {
              if (!result.startsWith('Error:')) _wroteFiles = true;
              unchanged.clear();
            } else {
              unchanged[key] = result;
            }
          }
        }
        messages.add(_toolResult(call, name, result));
      }
      if (!fresh) round--;
    }
    final lastAsk = task.lastAsk;
    if (lastAsk == null) return stopped;
    final reply = await _replyWithoutTools(messages, lastAsk, task);
    if (reply == null) return stopped;
    return task.notesPartialAnswer ? '$reply\n\n$_partialAnswerNote' : reply;
  }

  /// The model's reply to [messages], offered [tools], thinking and
  /// capped as [task] says.
  Future<Map<String, dynamic>> _chat(
    List<Map<String, dynamic>> messages,
    List<Map<String, dynamic>> tools,
    AgentTask task,
  ) => _model.chat(
    messages,
    tools,
    think: task.think,
    cancel: _cancelToken,
    onText: hooks.onText,
    maxTokens: task.maxTokens,
  );

  /// The message answering [call] of the tool [name] with [result].
  static Map<String, dynamic> _toolResult(
    Object? call,
    String name,
    String result,
  ) => {
    ...ModelMessage.of(ModelMessage.toolRole, result),
    ModelMessage.toolNameKey: name,
    ModelMessage.toolCallIdKey: ?(call is Map
        ? call[ModelMessage.idKey]
        : null),
  };

  /// The text of the model's reply to [messages] then [ask], offered no
  /// tool, as an answer from what it read: a call it still writes is left
  /// out, as none is run, and a reply that is only a call is asked for
  /// again, saying so; null when no text is left.
  Future<String?> _replyWithoutTools(
    List<Map<String, dynamic>> messages,
    String ask,
    AgentTask task,
  ) async {
    Future<Map<String, dynamic>> reply(String ask) {
      _cancelToken.throwIfCancelled();
      final asked = [...messages, ModelMessage.user(ask)];
      _budget.fit(asked, const []);
      return _chat(asked, const [], task);
    }

    final first = await reply(ask);
    var text = _textOf(first);
    final calls = first[ModelMessage.toolCallsKey];
    // Offered no tool, MiMo wrote a bare call in 2 runs of 6; the same
    // request writes the same call
    if (text.isEmpty && calls is List && calls.isNotEmpty) {
      text = _textOf(
        await reply(
          '$ask Your last reply was a tool call, which can\'t run any '
          'more: write your answer as text.',
        ),
      );
    }
    return text.isEmpty ? null : text;
  }

  /// The trimmed text of the model's [reply], empty when it wrote none.
  static String _textOf(Map<String, dynamic> reply) =>
      reply[ModelMessage.contentKey]?.toString().trim() ?? '';

  /// Runs the one of [skills] called [name], reporting it to
  /// [CodeEditHooks.onStep]; failures, such as a tool the model wasn't
  /// given, come back as text so the model can correct itself.
  Future<String> _runSkill(
    List<AiSkill> skills,
    String name,
    Map<String, dynamic> arguments,
  ) async {
    _reportStep(skills, name, arguments);
    final skill = skills.where((s) => s.name == name).firstOrNull;
    if (skill == null) return 'Error: unknown tool $name';
    try {
      return await skill.run(arguments);
    } on FormatException catch (e) {
      return 'Error: ${e.message}';
    } on FileSystemException catch (e) {
      return 'Error: ${e.message} ${e.path ?? ''}';
    } on StateError catch (e) {
      return 'Error: ${e.message}';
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
        arguments['path'] ??
        arguments['text'] ??
        arguments['changes'] ??
        arguments['command'];
    final to = arguments['new_path'];
    hooks.onStep(
      subject == null
          ? '$icon $name'
          : '$icon $name $subject${to == null ? '' : ' → $to'}',
    );
  }
}
