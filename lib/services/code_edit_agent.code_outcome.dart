part of 'code_edit_agent.dart';

/// What code did of a request before any model read it.
class CodeOutcome {
  /// What code carried out whole, or refuses to: [text] is the reply.
  const CodeOutcome.done(this.text, {required this.changed}) : isDone = true;

  /// What code did of the request, the model going on with what [text]
  /// tells is left.
  const CodeOutcome.begun(this.text, {required this.changed}) : isDone = false;

  /// The reply for the user, or what the model is told of the request.
  final String text;

  /// Whether a file changed.
  final bool changed;

  /// Whether nothing is left for the model.
  final bool isDone;
}
