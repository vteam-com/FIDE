/// The open project's quality as a task changing its files found it, so
/// the task's outcome can tell what it did for the score.
class QualityBaseline {
  /// Creates the baseline of [score] at [savedRevision].
  const QualityBaseline({required this.score, required this.savedRevision});

  /// The quality score before the task; null when it was not known yet.
  final int? score;

  /// The saved files' revision before the task: still this one after it
  /// when the task wrote no file.
  final int savedRevision;
}
