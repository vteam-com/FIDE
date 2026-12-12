import 'package:fide/models/status_tone.dart';

/// A message to show the user, in the tone of its meaning: how a panel
/// action ended, or what is wrong on the editor's caret line.
class ActionOutcome {
  /// What to tell the user.
  final String message;

  /// The meaning of [message]: success, failure or plain information.
  final StatusTone tone;

  /// The action failed with [message].
  const ActionOutcome.failure(this.message) : tone = StatusTone.error;

  /// The action ended with nothing done, explained by [message].
  const ActionOutcome.info(this.message) : tone = StatusTone.info;

  /// The action ended with [message], in [tone]'s meaning.
  const ActionOutcome.toned(this.message, this.tone);

  /// The action succeeded with [message].
  const ActionOutcome.success(this.message) : tone = StatusTone.success;

  /// Whether the action succeeded.
  bool get succeeded => tone == StatusTone.success;

  @override
  int get hashCode => Object.hash(message, tone);

  @override
  bool operator ==(Object other) =>
      other is ActionOutcome && other.message == message && other.tone == tone;
}
