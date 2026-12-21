import 'dart:async';
import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';

/// What a run sent to a [KeptIsolate] answers: its [value], or the
/// [error] it threw with its [stack].
typedef _Answer = ({Object? value, Object? error, String? stack});

/// An isolate kept for the runs given to it, which it runs one after
/// another off the UI thread, as [Isolate.run] does, but in the same
/// isolate each time: what a run builds once and keeps in the isolate's
/// statics, such as a word list of hundreds of thousands of words, serves
/// the runs after it instead of being built again.
///
/// Spawned at the first run, and again after [close], or after it ended
/// while a run waited.
class KeptIsolate {
  /// Creates the isolate's keeper, naming it [debugName] in the debugger.
  KeptIsolate(this.debugName);

  /// The isolate's name in the debugger.
  final String debugName;

  /// The isolate and the port taking its runs, once spawned.
  Future<({Isolate isolate, SendPort runs})>? _spawned;

  /// The result of [computation], run in the kept isolate; throws what it
  /// threw. [computation] must capture nothing an isolate can't receive,
  /// as for [Isolate.run], and so must what it returns or throws.
  Future<R> run<R>(FutureOr<R> Function() computation) async {
    final spawned = _spawned ??= _spawn();
    final Isolate isolate;
    final SendPort runs;
    try {
      (:isolate, :runs) = await spawned;
    } on IsolateSpawnException {
      if (identical(_spawned, spawned)) _spawned = null;
      rethrow;
    }
    final reply = ReceivePort();
    // An isolate ending before it answers, killed or failing, answers null
    isolate.addOnExitListener(reply.sendPort);
    try {
      runs.send((computation, reply.sendPort));
    } on ArgumentError {
      // The computation captures what can't cross: no answer will come
      isolate.removeOnExitListener(reply.sendPort);
      reply.close();
      rethrow;
    }
    final answer = await reply.first as _Answer?;
    isolate.removeOnExitListener(reply.sendPort);
    if (answer == null) {
      if (identical(_spawned, spawned)) _spawned = null;
      throw StateError(AppStrings.debugNameEndedBeforeAnswering(debugName));
    }
    if (answer.error case final error?) {
      Error.throwWithStackTrace(error, StackTrace.fromString(answer.stack!));
    }
    return answer.value as R;
  }

  /// Ends the isolate, dropping what its runs kept; a run waiting for its
  /// answer throws a [StateError].
  Future<void> close() async {
    final spawned = _spawned;
    _spawned = null;
    (await spawned)?.isolate.kill();
  }

  /// Spawns the isolate, returning it with the port taking its runs.
  Future<({Isolate isolate, SendPort runs})> _spawn() async {
    final ready = ReceivePort();
    final isolate = await Isolate.spawn(
      _serve,
      ready.sendPort,
      debugName: debugName,
      // An error a run leaves uncaught doesn't drop what the runs kept
      errorsAreFatal: false,
    );
    return (isolate: isolate, runs: await ready.first as SendPort);
  }

  /// Isolate entry: sends the port taking the runs through [ready], then
  /// answers each `(computation, reply)` through `reply` with an [_Answer].
  static void _serve(SendPort ready) {
    final runs = RawReceivePort();
    runs.handler = (Object? message) {
      final (computation, reply) =
          message as (FutureOr<Object?> Function(), SendPort);
      // Whatever the run throws is its answer, as for Isolate.run: the
      // caller waits for one, across the isolate's boundary
      Future.sync(computation).then(
        (value) => _reply(reply, (value: value, error: null, stack: null)),
        onError: (Object error, StackTrace stack) =>
            _reply(reply, (value: null, error: error, stack: '$stack')),
      );
    };
    ready.send(runs.sendPort);
  }

  /// Sends [answer] through [reply]; when what it holds can't cross to the
  /// caller, a [RemoteError] saying what it was instead.
  static void _reply(SendPort reply, _Answer answer) {
    try {
      reply.send(answer);
    } on ArgumentError catch (refusal, stack) {
      reply.send((
        value: null,
        error: RemoteError(
          '${answer.error ?? refusal}',
          answer.stack ?? '$stack',
        ),
        stack: answer.stack ?? '$stack',
      ));
    }
  }
}
