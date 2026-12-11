/// Tells a task still current from one a newer start, a stop or a reset
/// superseded: each start takes an id, and an outcome is kept only while
/// its id [holds], so a slow task finishing late changes nothing.
class Generations {
  /// The id of the latest start, or of the last [supersede].
  int _current = 0;

  /// The current id, to check later through [holds], without superseding
  /// the task holding it: a task joining the current generation, such as a
  /// run a reset ends.
  int get current => _current;

  /// Whether the task started as [id] is still current: no [start] nor
  /// [supersede] came since.
  bool holds(int id) => id == _current;

  /// Supersedes every task started so far and returns the id of the new
  /// one, which [holds] until the next [start] or [supersede].
  int start() => ++_current;

  /// Supersedes every task started so far, such as on a stop or a reset.
  void supersede() => _current++;
}
