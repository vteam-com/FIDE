import 'dart:async';

import 'package:fide/models/debug_variable.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/models/debug_frame.dart';
import 'package:fide/models/debug_event.dart';
import 'package:fide/models/breakpoints.dart';
import 'package:fide/models/debug_state.dart';
import 'package:fide/models/run_view.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/run_view_notifier.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/watch_expressions_notifier.dart';
import 'package:fide/services/debug_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A debug session answering from what the test sets, recording what it
/// is asked.
class _FakeDebugSession implements DebugSession {
  final StreamController<DebugEvent> _events =
      StreamController<DebugEvent>.broadcast();

  final List<Breakpoints> breakpoints = [];
  final List<DebugStep> steps = [];
  final List<String> opened = [];
  int pauses = 0;
  bool disposed = false;

  List<DebugFrame> stack = const [
    DebugFrame('runZoned'),
    DebugFrame('Counter.add', location: SourceLocation('/p/lib/a.dart', 7)),
    DebugFrame('main', location: SourceLocation('/p/lib/main.dart', 3)),
  ];

  @override
  Stream<DebugEvent> get events => _events.stream;

  /// Reports [event] as the app's.
  void emit(DebugEvent event) => _events.add(event);

  @override
  Future<List<DebugVariable>> children(String objectId) async {
    opened.add(objectId);
    return const [DebugVariable('count', '2')];
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _events.close();
  }

  @override
  Future<DebugVariable> evaluate(int frameIndex, String expression) async =>
      DebugVariable(expression, 'at $frameIndex');

  @override
  Future<List<DebugFrame>> frames() async => stack;

  @override
  Future<void> pause() async => pauses++;

  @override
  Future<void> resume(DebugStep step) async => steps.add(step);

  @override
  Future<void> setBreakpoints(Breakpoints breakpoints) async =>
      this.breakpoints.add(breakpoints);

  @override
  Future<List<DebugVariable>> variables(int frameIndex) async => [
    DebugVariable('frame', '$frameIndex', childrenId: 'objects/$frameIndex'),
  ];
}

void main() {
  late _FakeDebugSession session;
  late ProviderContainer container;
  final target = settableProvider<(String, String)?>((_ /*ref*/) => null);
  const app = ('debug', 'ws://127.0.0.1:1/ws');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    session = _FakeDebugSession();
    container = ProviderContainer(
      overrides: [
        debugConnectorProvider.overrideWithValue((_) async => session),
        debugTargetProvider.overrideWith((ref) => ref.watch(target)),
      ],
    );
    addTearDown(container.dispose);
    // Kept alive, as the app's menus keep it
    container.listen(debuggerProvider, (_, _) {});
  });

  DebugState debug() => container.read(debuggerProvider);

  /// Starts debugging the app, then lets it attach.
  Future<void> attach() async {
    container.read(target.notifier).set(app);
    await pumpEventQueue();
  }

  /// Pauses the app, then lets the debugger read the pause.
  Future<void> pauseApp() async {
    session.emit(const DebugEvent.paused('Paused on breakpoint'));
    await pumpEventQueue();
  }

  test('attaches to a debug app, giving it the breakpoints', () async {
    await container
        .read(breakpointsProvider.notifier)
        .toggle('/p/lib/a.dart', 7);

    await attach();

    expect(debug().status, DebugStatus.running);
    expect(debug().runId, 'debug');
    expect(session.breakpoints.last.linesOf('/p/lib/a.dart'), {7});
  });

  test('gives the app each change of the breakpoints', () async {
    await attach();

    await container
        .read(breakpointsProvider.notifier)
        .toggle('/p/lib/a.dart', 9);
    await pumpEventQueue();

    expect(session.breakpoints.last.linesOf('/p/lib/a.dart'), {9});
  });

  test('a pause shows the first frame with a file, its variables and '
      'watch expressions, and opens the Debug view', () async {
    await container.read(watchExpressionsProvider.notifier).add('count + 1');
    await attach();

    await pauseApp();

    final state = debug();
    expect(state.status, DebugStatus.paused);
    expect(state.pauseReason, 'Paused on breakpoint');
    expect(state.selectedFrame, 1);
    expect(state.shownLocation, const SourceLocation('/p/lib/a.dart', 7));
    expect([for (final v in state.variables) v.value], ['1']);
    expect(state.watches['count + 1']?.value, 'at 1');
    expect(container.read(runViewProvider), RunView.debug);
    expect(container.read(debugPausedCountProvider), 1);
  });

  test('showing another frame reads its variables', () async {
    await attach();
    await pauseApp();

    await container.read(debuggerProvider.notifier).selectFrame(2);

    expect(debug().selectedFrame, 2);
    expect([for (final v in debug().variables) v.value], ['2']);
  });

  test('opening a variable reads its fields once', () async {
    await attach();
    await pauseApp();
    final debugger = container.read(debuggerProvider.notifier);

    await debugger.expand('objects/1');
    await debugger.expand('objects/1');

    expect(session.opened, ['objects/1']);
    expect(debug().children['objects/1']?.single.name, 'count');
  });

  test('steps and resumes the paused app, which runs again', () async {
    await attach();
    await pauseApp();
    final debugger = container.read(debuggerProvider.notifier);

    await debugger.resume(DebugStep.over);
    session.emit(const DebugEvent.resumed());
    await pumpEventQueue();

    expect(session.steps, [DebugStep.over]);
    expect(debug().status, DebugStatus.running);
    expect(debug().frames, isEmpty);
    expect(container.read(debugPausedCountProvider), 0);
  });

  test('detaches once the app stops', () async {
    await attach();

    container.read(target.notifier).set(null);
    await pumpEventQueue();

    expect(debug().status, DebugStatus.detached);
    expect(session.disposed, isTrue);
  });

  test('the paused count never creates the debugger', () {
    final fresh = ProviderContainer();
    addTearDown(fresh.dispose);

    expect(fresh.read(debugPausedCountProvider), 0);
    expect(fresh.read(debuggerProvider.exists), isFalse);
  });
}
