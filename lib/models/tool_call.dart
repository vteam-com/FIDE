import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/model_message.dart';

/// One call of a tool a model's reply asks for, read from its
/// `tool_calls` entry: the tool's [name], its [arguments] and the [id]
/// the tool's result repeats.
class ToolCall {
  /// Creates the call of tool [name] with [arguments], under [id].
  const ToolCall({required this.name, required this.arguments, this.id});

  /// The tool called; empty when the model named none.
  final String name;

  /// The arguments, by name; none when the model gave no object.
  final Map<String, dynamic> arguments;

  /// The call's id, which the message answering it repeats; null when the
  /// model gave none.
  final Object? id;

  /// The call [entry] describes, an Ollama `tool_calls` entry; null when
  /// it is malformed, naming no function.
  static ToolCall? parse(Object? entry) {
    final function = entry is Map ? entry[ModelMessage.functionKey] : null;
    if (function is! Map) return null;
    final given = function[ModelMessage.argumentsKey];
    return ToolCall(
      name: function[DataKeys.name]?.toString() ?? '',
      arguments: given is Map<String, dynamic>
          ? given
          : const <String, dynamic>{},
      id: (entry as Map)[ModelMessage.idKey],
    );
  }
}
