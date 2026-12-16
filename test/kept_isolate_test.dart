import 'dart:isolate';

import 'package:fide/services/kept_isolate.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs counted in the isolate reading it, as a run keeps what it built.
int _runs = 0;

/// Counts a run in the isolate running it, returning the count.
int _countRun() => ++_runs;

/// The name of the isolate running it.
String? _isolateName() => Isolate.current.debugName;

void main() {
  const name = 'Kept for a test';
  late KeptIsolate kept;

  setUp(() => kept = KeptIsolate(name));
  tearDown(() => kept.close());

  test('runs off the calling isolate, in the same isolate each time', () async {
    expect(await kept.run(_isolateName), name);
    expect(await kept.run(_countRun), 1);
    expect(await kept.run(_countRun), 2);
    // The calling isolate counted nothing
    expect(_runs, 0);
  });

  test('throws what a run threw, and runs the next', () async {
    await expectLater(
      kept.run<int>(() => throw StateError('no')),
      throwsA(isA<StateError>()),
    );
    expect(await kept.run(_countRun), 1);
  });

  test('closed, starts afresh at the next run', () async {
    expect(await kept.run(_countRun), 1);
    await kept.close();
    expect(await kept.run(_countRun), 1);
  });
}
