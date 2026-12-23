import 'package:fide/services/debouncer.dart';

/// Holds actions back until the user's interaction pauses: each action
/// waits [pause] after the last [touch] (a key, a click, a pointer move)
/// before it runs, so background work never competes with the UI while
/// the user works.
///
/// A [touch] costs nothing while no action waits, so every pointer move
/// can report itself.
class IdleGate {
  /// Creates a gate releasing its actions once the user pauses [pause].
  IdleGate(Duration pause) : _pause = Debouncer(pause);

  final Debouncer _pause;

  /// Actions waiting for the pause, in the order they were given.
  final List<void Function()> _waiting = [];

  /// Tells the gate the user interacts now, restarting the wait.
  void touch() {
    if (_waiting.isNotEmpty) _pause.run(_release);
  }

  /// Runs [action] once the user's interaction pauses; the function
  /// returned drops it, if it hasn't run yet.
  void Function() whenIdle(void Function() action) {
    _waiting.add(action);
    _pause.run(_release);
    return () => _waiting.remove(action);
  }

  /// Drops every waiting action.
  void dispose() {
    _pause.cancel();
    _waiting.clear();
  }

  /// Runs the waiting actions, each once.
  void _release() {
    final actions = [..._waiting];
    _waiting.clear();
    for (final action in actions) {
      action();
    }
  }
}
