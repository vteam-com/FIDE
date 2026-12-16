import 'dart:async';

import 'package:fide/constants/core_constants.dart';

part 'analysis_queue.queued_run.dart';

/// Runs the project-wide analyses, every one sharing this queue: at most
/// [limit] at once, so a save rerunning about ten of them, each in an
/// isolate of its own, never takes every core from the editor and the
/// local AI model; one at a time for each owner (an analysis), a run
/// waiting for its owner's run before it to end, even a superseded one,
/// whose isolate can't be stopped and still takes a core.
///
/// A run waits in the order it was asked for: the quality's sources,
/// built first for the title bar's score, rerun first after a save. A
/// newer run of an owner drops its run still waiting, which never starts,
/// and a run whose `isCurrent` turned false, before it starts or while it
/// runs, ends with null, so a stale result never lands.
class AnalysisQueue {
  /// Creates a queue running at most [limit] analyses at once.
  AnalysisQueue({this.limit = AppMetric.analysisRunsMax});

  /// Most runs going at once.
  final int limit;

  /// The runs asked for and not started, oldest first.
  final List<_QueuedRun<Object?>> _waiting = [];

  /// The owners with a run going.
  final Set<Object> _running = {};

  /// Runs [task] for [owner] once a slot is free and [owner]'s run before
  /// it ended, unless [isCurrent] is false by then; drops [owner]'s run
  /// still waiting, which ends with null. Ends with [task]'s result, or
  /// null when skipped or when [isCurrent] turned false while [task] ran;
  /// a failure of a current run is rethrown.
  Future<T?> run<T>(
    Object owner,
    Future<T> Function() task, {
    required bool Function() isCurrent,
  }) {
    _waiting.removeWhere((queued) {
      if (queued.owner != owner) return false;
      queued.skip();
      return true;
    });
    final queued = _QueuedRun<T>(owner, task, isCurrent);
    _waiting.add(queued);
    _startNext();
    return queued.result;
  }

  /// Starts the oldest runs waiting whose owner has none going, while a
  /// slot is free, skipping those no longer current.
  void _startNext() {
    while (_running.length < limit) {
      final index = _waiting.indexWhere(
        (queued) => !_running.contains(queued.owner),
      );
      if (index < 0) return;
      final next = _waiting.removeAt(index);
      if (!next.isCurrent()) {
        next.skip();
        continue;
      }
      _running.add(next.owner);
      unawaited(
        next.start().whenComplete(() {
          _running.remove(next.owner);
          _startNext();
        }),
      );
    }
  }
}
