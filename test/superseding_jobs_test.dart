import 'dart:async';

import 'package:fide/services/superseding_jobs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Lets every queued job run.
  Future<void> settle() => pumpEventQueue();

  test('a later job of a kind supersedes the ones queued before', () async {
    final jobs = SupersedingJobs();
    final ran = <String>[];
    final blocker = Completer<void>();
    jobs.add(() => blocker.future, isAlive: () => true, onError: (_) {});
    for (final file in ['a', 'b', 'c']) {
      jobs.add(
        () async => ran.add(file),
        kind: #show,
        isAlive: () => true,
        onError: (_) {},
      );
    }
    jobs.add(
      () async => ran.add('refresh'),
      kind: #refresh,
      isAlive: () => true,
      onError: (_) {},
    );
    blocker.complete();
    await settle();

    expect(ran, ['c', 'refresh']);
  });

  test('reset drops the jobs queued before, and their errors', () async {
    final jobs = SupersedingJobs();
    final ran = <String>[];
    final errors = <Object>[];
    final blocker = Completer<void>();
    jobs.add(
      () async {
        await blocker.future;
        throw StateError('old project');
      },
      isAlive: () => true,
      onError: errors.add,
    );
    jobs.add(
      () async => ran.add('old'),
      isAlive: () => true,
      onError: errors.add,
    );
    jobs.reset();
    jobs.add(
      () async => ran.add('new'),
      isAlive: () => true,
      onError: errors.add,
    );
    blocker.complete();
    await settle();

    expect(ran, ['new']);
    expect(errors, isEmpty);
  });

  test('a failing job reports its error and the next one runs', () async {
    final jobs = SupersedingJobs();
    final ran = <String>[];
    final errors = <Object>[];
    jobs.add(
      () async => throw StateError('broken'),
      isAlive: () => true,
      onError: errors.add,
    );
    jobs.add(
      () async => ran.add('next'),
      isAlive: () => true,
      onError: errors.add,
    );
    await settle();

    expect(errors.single, isA<StateError>());
    expect(ran, ['next']);
  });

  test('a superseded job calls onSuperseded instead of running', () async {
    final jobs = SupersedingJobs();
    final ran = <String>[];
    final skipped = <String>[];
    final blocker = Completer<void>();
    jobs.add(() => blocker.future, isAlive: () => true, onError: (_) {});
    for (final file in ['a', 'b']) {
      jobs.add(
        () async => ran.add(file),
        kind: #show,
        isAlive: () => true,
        onError: (_) {},
        onSuperseded: () => skipped.add(file),
      );
    }
    blocker.complete();
    await settle();

    expect(ran, ['b']);
    expect(skipped, ['a']);
  });

  test('a job failing once dropped calls onSuperseded', () async {
    final jobs = SupersedingJobs();
    final errors = <Object>[];
    var superseded = 0;
    final started = Completer<void>();
    final failing = Completer<void>();
    jobs.add(
      () async {
        started.complete();
        await failing.future;
        throw StateError('too late');
      },
      isAlive: () => true,
      onError: errors.add,
      onSuperseded: () => superseded++,
    );
    await started.future;
    jobs.reset();
    failing.complete();
    await pumpEventQueue();

    expect(errors, isEmpty);
    expect(superseded, 1);
  });

  test('a job failing once a later one of its kind is queued calls '
      'onSuperseded, not onError', () async {
    final jobs = SupersedingJobs();
    final errors = <Object>[];
    var superseded = 0;
    final started = Completer<void>();
    final failing = Completer<void>();
    jobs.add(
      () async {
        started.complete();
        await failing.future;
        throw StateError('too late');
      },
      kind: #preview,
      isAlive: () => true,
      onError: errors.add,
      onSuperseded: () => superseded++,
    );
    await started.future;
    jobs.add(
      () async {},
      kind: #preview,
      isAlive: () => true,
      onError: errors.add,
    );
    failing.complete();
    await pumpEventQueue();

    expect(errors, isEmpty);
    expect(superseded, 1);
  });
}
