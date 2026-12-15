import 'dart:async';
import 'dart:io';

import 'package:fide/models/debug_command.dart';
import 'package:fide/models/debug_event.dart';
import 'package:fide/models/debug_state.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/models/run_view.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/run_view_notifier.dart';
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

/// The debugger; see [DebuggerNotifier].
final debuggerProvider = NotifierProvider<DebuggerNotifier, DebugState>(
  DebuggerNotifier.new,
);

/// Whether the app debugged is paused, read through [follow], never
/// creating the debugger: 1 when paused, else 0, the Run & Debug tab's
/// badge, as a pause waits on the user.
final Provider<int> debugPausedCountProvider = follow(
  debuggerProvider,
  (debug) => debug.isPaused ? 1 : 0,
  none: 0,
);

/// The app debugged: the first app running in debug mode, as the id of
/// the action running it and its VM service's address; null when none.
final debugTargetProvider = Provider<(String, String)?>(
  (ref) => ref.watch(
    commandRunnerProvider.select(
      (runs) => runs.vmServices.entries
          .map((entry) => (entry.key, entry.value))
          .firstOrNull,
    ),
  ),
);

/// The debugger of the app the Run & Debug tab runs in debug mode: it
/// attaches once the app runs, gives it the project's breakpoints as they
/// change, and when the app pauses reads its stack, the variables and the
/// watch expressions of the frame shown, revealing that frame's line in
/// the editor. Kept, so a pause outlives the panels showing it.
///
/// A pause or a resume supersedes the reads of the one before, so a slow
/// read never shows the state of a pause that has ended.
class DebuggerNotifier extends Notifier<DebugState> {
  static final Logger _logger = Logger('DebuggerNotifier');

  /// Superseded by each attach and detach.
  final Generations _attaches = Generations();

  /// Superseded by each pause, resume and frame shown.
  final Generations _pauses = Generations();

  StreamSubscription<DebugEvent>? _events;

  DebugSession? _session;

  @override
  DebugState build() {
    ref.listen(debugTargetProvider, (_, target) => unawaited(_attach(target)));
    ref.listen(
      breakpointsProvider,
      (_, breakpoints) => unawaited(_session?.setBreakpoints(breakpoints)),
    );
    ref.listen(watchExpressionsProvider, (_, _) => unawaited(_showWatches()));
    ref.onDispose(() => unawaited(_close()));
    // An app debugged before the debugger was first read
    if (ref.read(debugTargetProvider) case final target?) {
      Future.microtask(() => _attach(target));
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

  /// Attaches to [target], the action id and VM service of the app to
  /// debug, after closing the session before; detaches when null.
  Future<void> _attach((String, String)? target) async {
    final attach = _attaches.start();
    await _close();
    if (!ref.mounted || !_attaches.holds(attach)) return;
    state = const DebugState();
    if (target == null) return;
    final (runId, uri) = target;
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
    state = DebugState(status: DebugStatus.running, runId: runId);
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
    // The Run & Debug tab opens on the pause, from whichever tab shows
    ref.read(runViewProvider.notifier).select(RunView.debug);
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
