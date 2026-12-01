part of 'code_edit_agent.dart';

/// Keeps a conversation within the model's [ChatModel.contextBudget]: a
/// local model slows down sharply as its context fills, and past it Ollama
/// would cut the start of the conversation, the request with it.
class ContextBudget {
  /// The budget in tokens; null when the model has none.
  final int? tokens;

  /// Creates a budget of [tokens].
  const ContextBudget(this.tokens);

  /// Keeps [messages], sent with [tools], within [tokens]: once they
  /// outgrow it, the output of the oldest calls, and the text they wrote,
  /// give way to a note, as the model can call the tool again, until they
  /// are back under [AppMetric.aiContextKeptShare] of it; the latest
  /// reply's calls stay whole.
  ///
  /// Returns whether it dropped anything.
  bool fit(
    List<Map<String, dynamic>> messages,
    List<Map<String, dynamic>> tools,
  ) {
    final budget = tokens;
    var size = _tokensOf([messages, tools]);
    if (budget == null || size <= budget) return false;
    final target = (budget * AppMetric.aiContextKeptShare).floor();
    final latest = messages.lastIndexWhere(
      (message) => message[ModelMessage.roleKey] == ModelMessage.assistantRole,
    );
    var dropped = false;
    for (var index = 0; index < latest; index++) {
      if (size <= target) return dropped;
      final message = messages[index];
      final smaller = _smaller(message);
      size -= _tokensOf(message) - _tokensOf(smaller);
      dropped |= !identical(smaller, message);
      messages[index] = smaller;
    }
    return dropped;
  }

  /// About how many tokens [value] takes, as JSON.
  static int _tokensOf(Object? value) =>
      jsonEncode(value).length ~/ AppMetric.aiCharsPerToken;

  /// [message] with a long tool output replaced by a note, or the long
  /// arguments of its calls by their size; [message] itself when neither.
  static Map<String, dynamic> _smaller(Map<String, dynamic> message) =>
      switch (message) {
        {
          ModelMessage.roleKey: ModelMessage.toolRole,
          ModelMessage.contentKey: final String content,
        }
            when content.length >= AppMetric.aiDroppableOutputChars =>
          {
            ...message,
            ModelMessage.contentKey:
                'Output dropped to save memory; call '
                '${message[ModelMessage.toolNameKey]} again if you need it.',
          },
        {
          ModelMessage.roleKey: ModelMessage.assistantRole,
          ModelMessage.toolCallsKey: final List calls,
        } =>
          {
            ...message,
            ModelMessage.toolCallsKey: [
              for (final call in calls) _withoutLongArguments(call),
            ],
          },
        _ => message,
      };

  /// [call] with each long argument, such as the content of a file it
  /// wrote, replaced by its size.
  static Object? _withoutLongArguments(Object? call) {
    if (call
        case final Map map &&
            {
              ModelMessage.functionKey:
                  final Map function &&
                  {ModelMessage.argumentsKey: final Map args},
            }) {
      return {
        ...map,
        ModelMessage.functionKey: {
          ...function,
          ModelMessage.argumentsKey: {
            for (final MapEntry(:key, :value) in args.entries)
              key: '$value'.length >= AppMetric.aiDroppableOutputChars
                  ? '(${'$value'.length} characters)'
                  : value,
          },
        },
      };
    }
    return call;
  }
}
