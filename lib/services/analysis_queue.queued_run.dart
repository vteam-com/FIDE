part of 'analysis_queue.dart';

/// A run asked of an [AnalysisQueue]: its [owner], its task and whether
/// it is still wanted.
class _QueuedRun<T> {
  _QueuedRun(this.owner, this._task, this.isCurrent);

  /// The analysis the run is for.
  final Object owner;

  /// Whether the run is still wanted: false once superseded.
  final bool Function() isCurrent;

  final Future<T> Function() _task;

  final Completer<T?> _result = Completer<T?>();

  /// Ends with the run's result; see [AnalysisQueue.run].
  Future<T?> get result => _result.future;

  /// Ends the run with null, never started.
  void skip() => _result.complete(null);

  /// Runs the task, ending [result] with its value, or its failure while
  /// current; never fails itself.
  Future<void> start() async {
    try {
      final value = await _task();
      _result.complete(isCurrent() ? value : null);
      // Any failure is the analysis's, handed to the provider awaiting it
    } on Object catch (error, stack) {
      if (isCurrent()) {
        _result.completeError(error, stack);
      } else {
        _result.complete(null);
      }
    }
  }
}
