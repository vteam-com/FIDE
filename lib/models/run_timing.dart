/// When a panel action's run started and, once it has its result, how
/// long it took: until it ended, or until the app it runs went live.
class RunTiming {
  /// When the run started.
  final DateTime startedAt;

  /// How long the run took to its result; null while it runs.
  final Duration? took;

  /// Creates the timing of a run started at [startedAt], which took [took]
  /// once it has its result.
  const RunTiming(this.startedAt, {this.took});

  /// Whether the run has its result.
  bool get isFinished => took != null;

  /// How long the run has run at [now], or took once finished.
  Duration elapsedAt(DateTime now) => took ?? now.difference(startedAt);

  /// This run finished at [now]; itself when it already was.
  RunTiming finishedAt(DateTime now) =>
      isFinished ? this : RunTiming(startedAt, took: now.difference(startedAt));
}
