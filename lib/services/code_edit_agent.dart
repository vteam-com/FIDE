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
import 'package:fide/models/compile_fix_result.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/file_changed_exception.dart';
import 'package:fide/models/file_dependencies.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/finding_kind.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/git_changes.dart';
import 'package:fide/models/grouping.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/model_message.dart';
import 'package:fide/models/plain_request.dart';
import 'package:fide/models/project_command.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/prompt_intent.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_declaration.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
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
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

part 'code_edit_agent.agent_file_edits.dart';
part 'code_edit_agent.agent_file_tools.dart';
part 'code_edit_agent.agent_insights.dart';
part 'code_edit_agent.agent_project_tools.dart';
part 'code_edit_agent.agent_skills.dart';
part 'code_edit_agent.agent_task.dart';
part 'code_edit_agent.ai_skill.dart';
part 'code_edit_agent.build_repairs.dart';
part 'code_edit_agent.build_state.dart';
part 'code_edit_agent.code_edit_hooks.dart';
part 'code_edit_agent.code_first.dart';
part 'code_edit_agent.code_outcome.dart';
part 'code_edit_agent.context_budget.dart';
part 'code_edit_agent.editing_skills.dart';
part 'code_edit_agent.file_excerpts.dart';
part 'code_edit_agent.insight_skills.dart';
part 'code_edit_agent.reading_skills.dart';
part 'code_edit_agent.reply_checks.dart';
part 'code_edit_agent.search_scope.dart';
part 'code_edit_agent.skill_arguments.dart';
part 'code_edit_agent.skill_result.dart';
part 'code_edit_agent.skill_runner.dart';
part 'code_edit_agent.tool_loop.dart';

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

  /// Appended to an edit's reply when no file changed, whatever it claims.
  static const String noFileChangedNote = 'No file was changed.';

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

  /// Runs each tool, for the model and for code.
  late final SkillRunner _runner = SkillRunner(hooks);

  /// Has the model carry out a task with the tools.
  late final ToolLoop _loop = ToolLoop(
    _model,
    runner: _runner,
    repairs: skills.repairs,
    cancelToken: _cancelToken,
    onText: hooks.onText,
  );

  /// Carries out what needs no model.
  late final CodeFirst _codeFirst = CodeFirst(skills, _runner, tools);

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
    tools.scope.restrictTo(question);
    try {
      final run = await _loop.run(_answerTask(question, history));
      return _checkedAnswer(run.reply);
    } finally {
      tools.scope.lift();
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
    final read = tools.scope.filesRead.length;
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
    final made = await _codeFirst.carryOut(request);
    if (made != null && made.isDone) return _claimed(made.text, made.changed);
    final run = await _loop.run(
      _editTask(made == null ? request : '$request\n\n${made.text}', history),
    );
    return _claimed(run.reply, run.changedProject || (made?.changed ?? false));
  }

  /// [reply], saying when no file [changed]: the model's summary can claim
  /// changes it never made.
  static String _claimed(String reply, bool changed) =>
      changed ? reply : '$reply\n\n$noFileChangedNote';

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

  /// Fixes the build that failed with [errors], with the user's [notes],
  /// and returns what was done: code repairs what has a single right fix
  /// ([BuildRepairs]), then the model what is left, if anything; a thinking
  /// model reasons before each step, as tracing errors to their cause needs
  /// it. What the model edited is put back when the same errors are left
  /// ([_putBackIfFutile]).
  ///
  /// Throws an [AiServiceException] when the model can't be reached, and
  /// an [AiCancelledException] after [cancel].
  Future<String> fixBuild(String errors, String notes) async {
    final repairs = skills.repairs;
    final state = await repairs.repair(errors);
    if (state.builds) {
      final made = AiStrings.aiBuildRepairedByCode(state.repaired);
      return PromptIntent.asksForChange(notes)
          ? '$made\n\n${await edit(notes, const [])}'
          : made;
    }
    final task = _fixBuildTask(await repairs.describe(state), notes);
    final run = await _loop.run(task);
    // What the user's own notes ask for stays, whatever it changes
    if (!run.canBePutBack || PromptIntent.asksForChange(notes)) {
      return run.reply;
    }
    final files = await _putBackIfFutile();
    return files.isEmpty
        ? run.reply
        : AiStrings.aiEditsPutBack(files, run.reply);
  }

  /// Puts back the files the model edited when the build still fails with
  /// the same errors: edits fixing none of them are strays for the user to
  /// find, as those of an Xcode project whose signing key the keychain
  /// refuses. Returns the files put back.
  Future<List<String>> _putBackIfFutile() async {
    final repairs = skills.repairs;
    final edits = tools.edits;
    if (edits.changed.isEmpty) return const [];
    final made = repairs.made;
    final isFutile = await repairs.failsAsBeforeEdits();
    // The last check may have repaired code, on top of the edits
    return isFutile && repairs.made == made ? edits.putBack() : const [];
  }

  /// The task fixing the build that failed with [errors], as
  /// [BuildRepairs.describe] tells them, with the user's [notes].
  AgentTask _fixBuildTask(String errors, String notes) => AgentTask(
    system: AiStrings.aiFixBuildSystem,
    conversation: [AgentMessage.user('$errors\n\n$notes')],
    stoppedMessage:
        'Stopped after ${AppMetric.aiMaxToolRounds} steps without a '
        'passing build.',
    skills: skills.of(edits: true),
    think: true,
    maxTokens: AppMetric.aiEditMaxTokens,
  );
}
