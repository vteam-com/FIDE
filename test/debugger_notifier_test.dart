import 'dart:async';

import 'package:fide/models/debug_variable.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/models/debug_frame.dart';
import 'package:fide/models/debug_event.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/breakpoints.dart';
import 'package:fide/models/debug_command.dart';
import 'package:fide/models/debug_state.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/providers/watch_expressions_notifier.dart';
import 'package:fide/services/debug_session.dart';
import 'package:fide/widget_services/native_menu_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  const platform = FlutterPlatform.macos;
  const other = FlutterPlatform.ios;
  const uri = 'ws://127.0.0.1:1/ws';
  const otherUri = 'ws://127.0.0.1:2/ws';
  late Map<String, _FakeDebugSession> sessions;
  late ProviderContainer container;
  final targets = settableProvider<Map<FlutterPlatform, String>>(
    (_ /*ref*/) => const {},
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    sessions = {uri: _FakeDebugSession(), otherUri: _FakeDebugSession()};
    container = ProviderContainer(
      overrides: [
        debugConnectorProvider.overrideWithValue(
          (address) async => sessions[address]!,
        ),
        debugTargetProvider.overrideWith(
          (ref, platform) => ref.watch(targets)[platform],
        ),
      ],
    );
    addTearDown(container.dispose);
    // Kept alive, as the app's menus keep the one shown
    container.listen(debuggerProvider(platform), (_, _) {});
  });

  _FakeDebugSession session() => sessions[uri]!;

  DebugState debug([FlutterPlatform of = platform]) =>
      container.read(debuggerProvider(of));

  DebuggerNotifier debugger() =>
      container.read(debuggerProvider(platform).notifier);

  /// Starts debugging the app on each of [platforms] ([platform] by
  /// default), then lets them attach.
  Future<void> attach([
    Map<FlutterPlatform, String> platforms = const {platform: uri},
  ]) async {
    container.read(targets.notifier).set(platforms);
    await pumpEventQueue();
  }

  /// Pauses the app of [paused], then lets the debugger read the pause.
  Future<void> pauseApp([_FakeDebugSession? paused]) async {
    (paused ?? session()).emit(const DebugEvent.paused('Paused on breakpoint'));
    await pumpEventQueue();
  }

  test('attaches to a debug app, giving it the breakpoints', () async {
    await container
        .read(breakpointsProvider.notifier)
        .toggle('/p/lib/a.dart', 7);

    await attach();

    expect(debug().status, DebugStatus.running);
    expect(debug().runId, platform.debugActionId);
    expect(session().breakpoints.last.linesOf('/p/lib/a.dart'), {7});
  });

  test('gives the app each change of the breakpoints', () async {
    await attach();

    await container
        .read(breakpointsProvider.notifier)
        .toggle('/p/lib/a.dart', 9);
    await pumpEventQueue();

    expect(session().breakpoints.last.linesOf('/p/lib/a.dart'), {9});
  });

  test('a pause shows the first frame with a file, its variables and '
      'watch expressions, and shows the Run & Debug tab', () async {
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
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.run);
    expect(container.read(debugPausedCountProvider), 1);
  });

  test('each platform debugs its own app: a pause shows its platform, '
      'the others running on', () async {
    container.listen(debuggerProvider(other), (_, _) {});
    await attach({platform: uri, other: otherUri});

    await pauseApp(sessions[otherUri]);

    expect(debug(other).status, DebugStatus.paused);
    expect(debug().status, DebugStatus.running);
    expect(debug(other).runId, other.debugActionId);
    expect(container.read(selectedPlatformProvider), other);
    expect(container.read(shownDebuggerProvider).isPaused, isTrue);
    expect(container.read(debugPausedCountProvider), 1);

    await pauseApp();

    expect(container.read(debugPausedCountProvider), 2);
    expect(container.read(selectedPlatformProvider), platform);
  });

  testWidgets('the Run menu commands the platform shown when chosen, '
      'though another in the same status was shown as it was built', (
    tester,
  ) async {
    container.listen(debuggerProvider(other), (_, _) {});
    await tester.runAsync(() async {
      await attach({platform: uri, other: otherUri});
      await pauseApp(sessions[otherUri]);
      await pauseApp();
    });
    late (BuildContext, WidgetRef) captured;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              captured = (context, ref);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final (context, ref) = captured;
    final run = NativeMenuBuilder(
      context: context,
      ref: ref,
    ).buildMenus().singleWhere((menu) => menu.label == AppStrings.run);
    final stepOver = run.menus
        .whereType<PlatformMenuItemGroup>()
        .expand((group) => group.members)
        .singleWhere((item) => item.label == DebugCommand.stepOver.label);

    await tester.runAsync(() async {
      await container.read(selectedPlatformProvider.notifier).select(other);
      stepOver.onSelected!();
      await pumpEventQueue();
    });

    expect(sessions[otherUri]!.steps, [DebugStep.over]);
    expect(session().steps, isEmpty);
  });

  test('showing another frame reads its variables', () async {
    await attach();
    await pauseApp();

    await debugger().selectFrame(2);

    expect(debug().selectedFrame, 2);
    expect([for (final v in debug().variables) v.value], ['2']);
  });

  test('opening a variable reads its fields once', () async {
    await attach();
    await pauseApp();

    await debugger().expand('objects/1');
    await debugger().expand('objects/1');

    expect(session().opened, ['objects/1']);
    expect(debug().children['objects/1']?.single.name, 'count');
  });

  test('steps and resumes the paused app, which runs again', () async {
    await attach();
    await pauseApp();

    await debugger().resume(DebugStep.over);
    session().emit(const DebugEvent.resumed());
    await pumpEventQueue();

    expect(session().steps, [DebugStep.over]);
    expect(debug().status, DebugStatus.running);
    expect(debug().frames, isEmpty);
    expect(container.read(debugPausedCountProvider), 0);
  });

  test('detaches once the app stops', () async {
    await attach();

    await attach(const {});

    expect(debug().status, DebugStatus.detached);
    expect(session().disposed, isTrue);
  });

  test('the paused count never creates a debugger', () {
    final fresh = ProviderContainer();
    addTearDown(fresh.dispose);

    expect(fresh.read(debugPausedCountProvider), 0);
    for (final platform in FlutterPlatform.values) {
      expect(fresh.read(debuggerProvider(platform).exists), isFalse);
    }
  });
}
