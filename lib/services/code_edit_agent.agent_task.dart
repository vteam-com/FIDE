part of 'code_edit_agent.dart';

/// One run of the agent's tool loop: what the model is told, the skills it
/// is given and how the run ends, so each kind of task (an edit, a build
/// fix, an answer) states its settings in one place.
class AgentTask {
  /// The system prompt, saying what the model is to do.
  final String system;

  /// The chat history, then the request itself.
  final List<Map<String, String>> conversation;

  /// The reply when the run stops before the model finishes.
  final String stoppedMessage;

  /// The tools the model may call.
  final List<AiSkill> skills;

  /// How many rounds of tool calls the run may take.
  final int maxRounds;

  /// Whether a thinking model reasons before each step.
  final bool think;

  /// Where each reply ends, in tokens; null for no end.
  final int? maxTokens;

  /// Asked of the model, offered no tool, once the run stops, so it
  /// answers from what it read; null to return [stoppedMessage] instead.
  final String? lastAsk;

  /// Whether a reply to [lastAsk] ends with a note that it may miss what
  /// the model didn't read.
  final bool notesPartialAnswer;

  /// Creates a task.
  const AgentTask({
    required this.system,
    required this.conversation,
    required this.stoppedMessage,
    required this.skills,
    this.maxRounds = AppMetric.aiMaxToolRounds,
    this.think = false,
    this.maxTokens,
    this.lastAsk,
    this.notesPartialAnswer = false,
  });
}
