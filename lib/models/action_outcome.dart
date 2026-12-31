import 'package:fide/models/status_tone.dart';
import 'package:flutter/foundation.dart';

/// A score a task changed, in percent, named [label], from [before] to
/// [after]: a file's coverage.
typedef ScoreChange = ({String label, int before, int after});

/// A message to show the user, in the tone of its meaning: how a panel
/// action ended, or what is wrong on the editor's caret line.
class ActionOutcome {
  /// The scores the action changed, told under [message]; the project's
  /// quality score apart, which every task's dialog tells.
  final List<ScoreChange> changes;

  /// What to tell the user.
  final String message;

  /// The meaning of [message]: success, failure or plain information.
  final StatusTone tone;

  /// The action failed with [message].
  const ActionOutcome.failure(this.message)
    : tone = StatusTone.error,
      changes = const [];

  /// The action ended with nothing done, explained by [message].
  const ActionOutcome.info(this.message)
    : tone = StatusTone.info,
      changes = const [];

  /// The action ended with [message], in [tone]'s meaning.
  const ActionOutcome.toned(this.message, this.tone) : changes = const [];

  /// The action succeeded with [message], having changed the scores of
  /// [changes].
  const ActionOutcome.success(this.message, {this.changes = const []})
    : tone = StatusTone.success;

  /// Whether the action succeeded.
  bool get succeeded => tone == StatusTone.success;

  @override
  int get hashCode => Object.hash(message, tone, Object.hashAll(changes));

  @override
  bool operator ==(Object other) =>
      other is ActionOutcome &&
      other.message == message &&
      other.tone == tone &&
      listEquals(other.changes, changes);
}
