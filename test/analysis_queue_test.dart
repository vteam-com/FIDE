import 'dart:async';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/services/analysis_queue.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tasks held until the test lets each end, recording which started and
/// how many ran at once.
class _HeldTasks {
  final Map<String, Completer<String>> _holds = {};
  final List<String> started = [];
  int running = 0;
  int mostRunning = 0;

  /// A task named [name], held until [finish] lets it end.
  Future<String> Function() task(String name) => () async {
    started.add(name);
    if (++running > mostRunning) mostRunning = running;
    final hold = _holds[name] = Completer<String>();
    try {
      return await hold.future;
    } finally {
      running--;
    }
  };

  /// Lets the task [name] end with its name, then lets the queue start
  /// what waits.
  Future<void> finish(String name) async {
    _holds[name]!.complete(name);
    await pumpEventQueue();
  }
}

void main() {
  bool current() => true;

  test('runs at most its limit at once, the others in turn', () async {
    final queue = AnalysisQueue();
    final tasks = _HeldTasks();
    const analyses = ['a', 'b', 'c', 'd'];

    final results = [
      for (final name in analyses)
        queue.run(name, tasks.task(name), isCurrent: current),
    ];
    await pumpEventQueue();
    expect(tasks.started, analyses.take(AppMetric.analysisRunsMax));

    for (final name in analyses) {
      await tasks.finish(name);
    }

    expect(await Future.wait(results), analyses);
    expect(tasks.started, analyses);
    expect(tasks.mostRunning, AppMetric.analysisRunsMax);
  });

  test('runs one analysis at a time, its newer run dropping the one '
      'waiting', () async {
    final queue = AnalysisQueue();
    final tasks = _HeldTasks();
    const owner = 'overview';

    final first = queue.run(owner, tasks.task('first'), isCurrent: current);
    final dropped = queue.run(owner, tasks.task('dropped'), isCurrent: current);
    final latest = queue.run(owner, tasks.task('latest'), isCurrent: current);
    // Another analysis takes the free slot meanwhile
    final other = queue.run('dart', tasks.task('other'), isCurrent: current);
    await pumpEventQueue();
    expect(tasks.started, ['first', 'other']);

    expect(await dropped, isNull);
    await tasks.finish('first');
    expect(tasks.started, ['first', 'other', 'latest']);
    await tasks.finish('latest');
    await tasks.finish('other');

    expect(await first, 'first');
    expect(await latest, 'latest');
    expect(await other, 'other');
  });

  test('a run superseded before it starts never starts', () async {
    final queue = AnalysisQueue(limit: 1);
    final tasks = _HeldTasks();
    var stale = false;

    queue.run('a', tasks.task('a'), isCurrent: current);
    final superseded = queue.run('b', tasks.task('b'), isCurrent: () => !stale);
    stale = true;
    await tasks.finish('a');

    expect(await superseded, isNull);
    expect(tasks.started, ['a']);
  });

  test('drops the result and the failure of a run superseded while it '
      'ran', () async {
    final queue = AnalysisQueue();
    var current = true;

    final result = queue.run('a', () async {
      current = false;
      return 'stale';
    }, isCurrent: () => current);
    final failure = queue.run<String>('b', () async {
      current = false;
      throw StateError('stale');
    }, isCurrent: () => current);

    expect(await result, isNull);
    expect(await failure, isNull);
  });

  test('a failed run frees its slot for the next one', () async {
    final queue = AnalysisQueue(limit: 1);

    final failed = queue.run<String>(
      'a',
      () async => throw StateError('broken'),
      isCurrent: current,
    );
    final next = queue.run('b', () async => 'next', isCurrent: current);

    await expectLater(failed, throwsStateError);
    expect(await next, 'next');
  });
}
