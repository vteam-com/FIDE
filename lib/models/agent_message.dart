import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/model_message.dart';
import 'package:fide/models/tool_call.dart';

/// One message of an agent's conversation with the model, typed: the
/// instructions, a line of the chat, a model reply or a tool's result.
/// It becomes Ollama's chat format ([ModelMessage]) only at the HTTP
/// boundary ([toJson]), the same JSON whichever way it was built.
class AgentMessage {
  /// A message from [role] saying [content].
  const AgentMessage._(this.role, this.content)
    : toolName = null,
      toolCallId = null,
      _reply = null;

  /// The instructions starting a conversation: [content].
  const AgentMessage.system(String content)
    : this._(ModelMessage.systemRole, content);

  /// What the user says: [content].
  const AgentMessage.user(String content)
    : this._(ModelMessage.userRole, content);

  /// The line [message] of the chat, the user's or the model's.
  AgentMessage.of(ChatMessage message)
    : this._(
        message.isUser ? ModelMessage.userRole : ModelMessage.assistantRole,
        message.content,
      );

  /// The result [content] of the tool [toolName] answering the call
  /// [toolCallId], when it had one.
  const AgentMessage.toolResult({
    required String this.toolName,
    required this.content,
    this.toolCallId,
  }) : role = ModelMessage.toolRole,
       _reply = null;

  /// The model's reply [json], as the model returned it: kept whole, so
  /// the model can replay what it keeps in other keys.
  AgentMessage.reply(Map<String, dynamic> json)
    : role = json[ModelMessage.roleKey]?.toString() ?? '',
      content = json[DataKeys.content]?.toString() ?? '',
      toolName = null,
      toolCallId = null,
      _reply = json;

  /// Who wrote the message: one of [ModelMessage]'s roles.
  final String role;

  /// The message's text; empty when a reply has none.
  final String content;

  /// The tool a tool result answers; null for other messages.
  final String? toolName;

  /// The id of the call a tool result answers; null for other messages
  /// and calls without one.
  final Object? toolCallId;

  /// The model's reply as it came, for a reply; null for other messages.
  final Map<String, dynamic>? _reply;

  /// Whether a reply asks for tool calls, well formed or not.
  bool get callsTools {
    final calls = _reply?[ModelMessage.toolCallsKey];
    return calls is List && calls.isNotEmpty;
  }

  /// The well-formed calls a reply asks for, in order; none for other
  /// messages.
  List<ToolCall> get calls {
    final calls = _reply?[ModelMessage.toolCallsKey];
    return [
      if (calls is List)
        for (final entry in calls) ?ToolCall.parse(entry),
    ];
  }

  /// The `tool_calls` entries of a reply, as the model wrote them; null
  /// for other messages and replies calling no tool.
  List<Object?>? get rawCalls => switch (_reply?[ModelMessage.toolCallsKey]) {
    final List<Object?> calls => calls,
    _ => null,
  };

  /// This tool result saying [content] instead.
  AgentMessage withContent(String content) => AgentMessage.toolResult(
    toolName: toolName ?? '',
    content: content,
    toolCallId: toolCallId,
  );

  /// This reply with its `tool_calls` entries replaced by [calls].
  AgentMessage withRawCalls(List<Object?> calls) =>
      AgentMessage.reply({...?_reply, ModelMessage.toolCallsKey: calls});

  /// The message in Ollama's chat format, sent to the model.
  Map<String, dynamic> toJson() =>
      _reply ??
      {
        ...ModelMessage.of(role, content),
        ModelMessage.toolNameKey: ?toolName,
        ModelMessage.toolCallIdKey: ?toolCallId,
      };
}
