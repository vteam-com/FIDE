import 'dart:async';
import 'dart:io';

import 'package:fide/models/debug_command.dart';
import 'package:fide/models/debug_event.dart';
import 'package:fide/models/debug_state.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:fide/providers/watch_expressions_notifier.dart';
import 'package:fide/services/debug_session.dart';
import 'package:fide/services/generations.dart';
import 'package:fide/services/vm_debug_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

/// Connects the debugger to the VM service at a `ws://` address.
typedef DebugConnector = Future<DebugSession> Function(String uri);

/// How the debugger connects to an app: [VmDebugSession.connect]; tests
/// give a fake.
final debugConnectorProvider = Provider<DebugConnector>(
  (_ /*ref*/) => VmDebugSession.connect,
);

/// Each platform's debugger, as each platform debugs its own app; see
/// [DebuggerNotifier]. Kept once created, so a pause outlives the panels
/// showing it.
final debuggerProvider =
    NotifierProvider.family<DebuggerNotifier, DebugState, FlutterPlatform>(
      DebuggerNotifier.new,
    );

/// The debugger of the platform the Run & Debug tab shows, the one the
/// title bar's toolbar, the Run menu and the editor's paused line follow.
final shownDebuggerProvider = Provider<DebugState>(
  (ref) => ref.watch(debuggerProvider(ref.watch(selectedPlatformProvider))),
);

/// The debugger [shownDebuggerProvider] tells of, through [read], to run
/// its commands.
DebuggerNotifier shownDebugger(ProviderRead read) =>
    read(debuggerProvider(read(selectedPlatformProvider)).notifier);

/// Whether each platform's app is paused, read through [follow], never
/// creating a debugger.
final List<Provider<int>> _pausedCounts = [
  for (final platform in FlutterPlatform.values)
    follow(
      debuggerProvider(platform),
      (debug) => debug.isPaused ? 1 : 0,
      none: 0,
    ),
];

/// How many apps debugged are paused, the Run & Debug tab's badge, as a
/// pause waits on the user; read through [follow], never creating a
/// debugger.
final debugPausedCountProvider = Provider<int>(
  (ref) => _pausedCounts.fold(0, (sum, paused) => sum + ref.watch(paused)),
);

/// The VM service address of a platform's app running in debug mode, as
/// its Debug action reports it; null when none runs.
final debugTargetProvider = Provider.family<String?, FlutterPlatform>(
  (ref, platform) => ref.watch(
    commandRunnerProvider.select(
      (runs) => runs.vmServices[platform.debugActionId],
    ),
  ),
);

/// The debugger of the app [platform]'s Debug action runs: it attaches
/// once the app runs, gives it the project's breakpoints as they change,
/// and when the app pauses reads its stack, the variables and the watch
/// expressions of the frame shown, then shows its platform in the Run &
/// Debug tab and reveals that frame's line in the editor.
///
/// A pause or a resume supersedes the reads of the one before, so a slow
/// read never shows the state of a pause that has ended.
class DebuggerNotifier extends Notifier<DebugState> {
  /// Creates the debugger of [platform]'s app.
  DebuggerNotifier(this.platform);

  static final Logger _logger = Logger('DebuggerNotifier');

  /// The platform whose app this debugger debugs.
  final FlutterPlatform platform;

  /// Superseded by each attach and detach.
  final Generations _attaches = Generations();

  /// Superseded by each pause, resume and frame shown.
  final Generations _pauses = Generations();

  StreamSubscription<DebugEvent>? _events;

  DebugSession? _session;

  @override
  DebugState build() {
    final target = debugTargetProvider(platform);
    ref.listen(target, (_, uri) => unawaited(_attach(uri)));
    ref.listen(
      breakpointsProvider,
      (_, breakpoints) => unawaited(_session?.setBreakpoints(breakpoints)),
    );
    ref.listen(watchExpressionsProvider, (_, _) => unawaited(_showWatches()));
    ref.onDispose(() => unawaited(_close()));
    // An app debugged before the debugger was first read
    if (ref.read(target) case final uri?) {
      Future.microtask(() => _attach(uri));
    }
    return const DebugState();
  }

  /// Opens the fields, elements or entries of the object [objectId].
  Future<void> expand(String objectId) async {
    final session = _session;
    if (session == null || state.children.containsKey(objectId)) return;
    final pause = _pauses.current;
    final children = await session.children(objectId);
    if (!_isCurrent(session, pause)) return;
    state = state.copyWith(children: {...state.children, objectId: children});
  }

  /// Applies the saved code to the app debugged with [kind].
  Future<void> hotReload(HotReload kind) async {
    if (state.runId case final id?) {
      await ref.read(commandRunnerProvider.notifier).reloadApp(id, kind);
    }
  }

  /// Pauses the app debugged.
  Future<void> pause() async => _session?.pause();

  /// Runs [command]: pauses the app, or resumes it by the command's step.
  Future<void> run(DebugCommand command) async {
    if (command.step case final step?) {
      await resume(step);
    } else {
      await pause();
    }
  }

  /// Resumes the paused app by [step].
  Future<void> resume(DebugStep step) async {
    _pauses.supersede();
    await _session?.resume(step);
  }

  /// Shows frame [index] of the paused stack: its variables and watch
  /// expressions, its line in the editor.
  Future<void> selectFrame(int index) async {
    if (!state.isPaused || index >= state.frames.length) return;
    state = state.copyWith(
      selectedFrame: index,
      variables: const [],
      children: const {},
      watches: const {},
    );
    await _showFrame(_pauses.start());
  }

  /// Stops the app debugged.
  void stop() {
    if (state.runId case final id?) {
      ref.read(commandRunnerProvider.notifier).stop(id);
    }
  }

  /// Attaches to the VM service at [uri] of the app to debug, after
  /// closing the session before; detaches when null.
  Future<void> _attach(String? uri) async {
    final attach = _attaches.start();
    await _close();
    if (!ref.mounted || !_attaches.holds(attach)) return;
    state = const DebugState();
    if (uri == null) return;
    final DebugSession session;
    try {
      session = await ref.read(debugConnectorProvider)(uri);
    } on IOException catch (e) {
      _logger.warning('Debugger not attached to $uri: $e');
      return;
    }
    if (!ref.mounted || !_attaches.holds(attach)) {
      await session.dispose();
      return;
    }
    _session = session;
    _events = session.events.listen(
      _onEvent,
      onDone: () {
        if (_session == session) unawaited(_attach(null));
      },
    );
    state = DebugState(
      status: DebugStatus.running,
      runId: platform.debugActionId,
    );
    await session.setBreakpoints(ref.read(breakpointsProvider));
  }

  /// Closes the session, leaving the app running.
  Future<void> _close() async {
    final session = _session;
    _session = null;
    _pauses.supersede();
    await _events?.cancel();
    _events = null;
    await session?.dispose();
  }

  /// Whether reads started for [pause] in [session] still show.
  bool _isCurrent(DebugSession session, int pause) =>
      ref.mounted && session == _session && _pauses.holds(pause);

  /// Shows a pause or a resume.
  void _onEvent(DebugEvent event) {
    if (event.reason case final reason?) {
      unawaited(_pausedFor(reason));
      return;
    }
    _pauses.supersede();
    if (state.isAttached) state = state.running();
  }

  /// Reads the stack of the app paused for [reason] and shows its first
  /// frame with a file.
  Future<void> _pausedFor(String reason) async {
    final session = _session;
    if (session == null) return;
    final pause = _pauses.start();
    final frames = await session.frames();
    if (!_isCurrent(session, pause)) return;
    final withFile = frames.indexWhere((frame) => frame.location != null);
    // The Run & Debug tab shows the pause on its platform, from whichever
    // tab and platform show
    showLeftPanelTab(ref.read, LeftPanelTab.run);
    unawaited(ref.read(selectedPlatformProvider.notifier).select(platform));
    state = DebugState(
      status: DebugStatus.paused,
      runId: state.runId,
      pauseReason: reason,
      frames: frames,
      selectedFrame: withFile < 0 ? 0 : withFile,
    );
    await _showFrame(pause);
  }

  /// Reads the variables and watch expressions of the frame shown, then
  /// reveals its line in the editor, unless [pause] ended meanwhile.
  Future<void> _showFrame(int pause) async {
    final session = _session;
    if (session == null) return;
    final frame = state.selectedFrame;
    final variables = await session.variables(frame);
    if (!_isCurrent(session, pause)) return;
    state = state.copyWith(variables: variables);
    await _showWatches();
    if (_isCurrent(session, pause) && state.shownLocation != null) {
      final location = state.shownLocation!;
      await openFileAtLine(ref.read, location.path, location.line);
    }
  }

  /// Evaluates the watch expressions in the frame shown, while paused.
  Future<void> _showWatches() async {
    final session = _session;
    if (session == null || !state.isPaused) return;
    final pause = _pauses.current;
    final frame = state.selectedFrame;
    final watches = {
      for (final expression in ref.read(watchExpressionsProvider))
        expression: await session.evaluate(frame, expression),
    };
    if (_isCurrent(session, pause)) {
      state = state.copyWith(watches: watches);
    }
  }
}
