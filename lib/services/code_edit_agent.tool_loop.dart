part of 'code_edit_agent.dart';

/// What a run of a [ToolLoop] ended with: the model's reply, whether a
/// tool changed the project on the way, and whether all it changed can be
/// put back ([AgentFileEdits.putBack]).
typedef AgentRun = ({String reply, bool changedProject, bool canBePutBack});

/// Has a model carry out an [AgentTask]: sends it the conversation, runs
/// the tools it calls and sends their results back, until it replies or
/// must be stopped.
class ToolLoop {
  /// Creates the loop asking [_model], running the tools with [_runner],
  /// some of which repair the build with [_repairs], stopped by
  /// [_cancelToken], the replies streaming in to [_onText].
  ToolLoop(
    this._model, {
    required this._runner,
    required this._repairs,
    required this._cancelToken,
    required this._onText,
  });

  /// Ends an answer the model gave once stopped, as it covers only what
  /// it read: asked for a typo, MiMo wrote "I checked every file in the
  /// project" after reading 7 of 267.
  static const String _partialAnswerNote =
      '(Note: the AI ran out of steps before reading every file, so this '
      'may miss other problems.)';

  final ChatModel _model;

  final SkillRunner _runner;

  final BuildRepairs _repairs;

  final AiCancelToken _cancelToken;

  final ReplyText? _onText;

  /// Keeps each conversation within the model's context.
  late final ContextBudget _budget = ContextBudget(_model.contextBudget);

  /// Whether a tool changed the project since [run] started.
  bool _changedProject = false;

  /// Whether no tool changed more than files it can put back since.
  bool _canBePutBack = true;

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
  Future<AgentRun> run(AgentTask task) async {
    _changedProject = false;
    _canBePutBack = true;
    final reply = await _replyOf(task);
    return (
      reply: reply,
      changedProject: _changedProject,
      canBePutBack: _canBePutBack,
    );
  }

  /// The reply [run] returns for [task].
  Future<String> _replyOf(AgentTask task) async {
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
          _runner.report(skills, name, arguments);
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
          final repairs = _repairs.made;
          final outcome = await _runner.run(skills, name, arguments);
          result = outcome.text;
          // check_build changes files when code repairs what it finds
          final repaired = _repairs.made != repairs;
          if (skill != null && key != null) {
            if (skill.changesProject || repaired) {
              if (repaired || !outcome.failed) {
                _changedProject = true;
                _canBePutBack = _canBePutBack && skill.canBePutBack;
              }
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
      onText: _onText,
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
}
