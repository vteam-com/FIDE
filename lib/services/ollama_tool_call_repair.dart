import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/model_message.dart';
import 'package:fide/models/text_tool_calls.dart';

/// Repairs the tool calls a local model gets wrong through Ollama: calls
/// written in the reply's text instead of as `tool_calls`, and calls
/// Ollama couldn't read, asked for again with what went wrong.
class OllamaToolCallRepair {
  /// Not instantiated: a namespace for [withWrittenCalls] and
  /// [unreadableCall].
  const OllamaToolCallRepair._();

  /// Told the model when Ollama couldn't read its tool call, as when
  /// qwen3-coder leaves out `</function>`: the same request would write
  /// the same broken call.
  static const Map<String, String> unreadableCall = {
    ModelMessage.roleKey: ModelMessage.userRole,
    DataKeys.content:
        'Your last tool call could not be read. Call the tool again, '
        'writing the whole call: every <parameter=…> closed by '
        '</parameter>, then </function> before </tool_call>.',
  };

  /// [reply], with the tool calls the model wrote in its text as its
  /// `tool_calls` when Ollama found none, so they run, and so the history
  /// shows the model proper calls rather than text it would imitate. A
  /// call started but never written is cut off the text: qwen3-coder
  /// ended 3 answers in 6 on a bare `<tool_call>`, shown to the user.
  static Map<String, dynamic> withWrittenCalls(Map<String, dynamic> reply) {
    final calls = reply[ModelMessage.toolCallsKey];
    if (calls is List && calls.isNotEmpty) return reply;
    final content = reply[DataKeys.content]?.toString() ?? '';
    if (!TextToolCalls.startsCall(content)) return reply;
    final written = TextToolCalls.parse(content);
    return {
      ...reply,
      DataKeys.content: TextToolCalls.textBefore(content),
      if (written.isNotEmpty) ModelMessage.toolCallsKey: written,
    };
  }
}
