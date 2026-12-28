import 'dart:async';
import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/app_frame.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/performance_state.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/services/debouncer.dart';
import 'package:fide/services/generations.dart';
import 'package:fide/services/performance_monitor.dart';
import 'package:fide/services/vm_performance_monitor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

/// Connects the performance monitor to the VM service at a `ws://`
/// address of the app built from the project at the root given.
typedef PerformanceConnector = Future<PerformanceMonitor> Function(
  String uri,
  String projectRoot,
);

/// How the performance monitor connects to an app:
/// [VmPerformanceMonitor.connect]; tests give a fake.
final performanceConnectorProvider = Provider<PerformanceConnector>(
  (_ /*ref*/) => VmPerformanceMonitor.connect,
);

/// The VM service address of a platform's app running in profile mode, as
/// its Profile action reports it; null when none runs.
final profileTargetProvider = Provider.family<String?, FlutterPlatform>(
  (ref, platform) => ref.watch(
    commandRunnerProvider.select(
      (runs) => runs.vmServices[platform.profileActionId],
    ),
  ),
);

/// The performance of each platform's app; see [PerformanceNotifier]. Kept
/// once created, so the frames recorded outlive the pane showing them.
final performanceProvider =
    NotifierProvider.family<
      PerformanceNotifier,
      PerformanceState,
      FlutterPlatform
    >(PerformanceNotifier.new);

/// Records the frames the app [platform]'s Debug or Profile action runs
/// draws, the debugged one when both run, once asked to: each one's time
/// and the widgets of the project rebuilt for it.
class PerformanceNotifier extends Notifier<PerformanceState> {
  /// Creates the recorder of [platform]'s app.
  PerformanceNotifier(this.platform);

  static final Logger _logger = Logger('PerformanceNotifier');

  /// The platform whose app is measured.
  final FlutterPlatform platform;

  /// Superseded by each attach and detach.
  final Generations _attaches = Generations();

  /// The frames recorded since they were last shown.
  final List<AppFrame> _pending = [];

  /// Shows the frames recorded a few times a second, not each as drawn.
  final Throttle _publish = Throttle(AppDuration.performancePublish);

  /// The widgets rebuilt for the frames not told yet, by frame number.
  final Map<int, List<RebuiltWidget>> _rebuilt = {};

  final List<StreamSubscription<Object?>> _subscriptions = [];

  PerformanceMonitor? _monitor;

  @override
  PerformanceState build() {
    ref.listen(debugTargetProvider(platform), (_, _) => _attachToApp());
    ref.listen(profileTargetProvider(platform), (_, _) => _attachToApp());
    ref.onDispose(() => unawaited(_close()));
    // An app run before its performance was first read
    if (_target != null) Future.microtask(_attachToApp);
    return const PerformanceState();
  }

  /// Forgets the frames recorded.
  void clear() {
    _forgetPending();
    state = state.copyWith(frames: const []).picking(null);
  }

  /// Picks the frame [number], or none when it already is.
  void pick(int number) =>
      state = state.picking(state.pickedNumber == number ? null : number);

  /// Starts recording the frames drawn, in place of those recorded before,
  /// or stops, keeping them.
  Future<void> setRecording({required bool on}) async {
    final monitor = _monitor;
    if (monitor == null || on == state.isRecording) return;
    if (on) {
      clear();
    } else {
      _show();
    }
    state = state.copyWith(isRecording: on);
    if (state.countsRebuilds) await monitor.countRebuilds(on: on);
  }

  /// The address of the app to measure, debugged when [isDebug]; null when
  /// none runs.
  ({String uri, bool isDebug})? get _target {
    if (ref.read(debugTargetProvider(platform)) case final uri?) {
      return (uri: uri, isDebug: true);
    }
    final profiled = ref.read(profileTargetProvider(platform));
    return profiled == null ? null : (uri: profiled, isDebug: false);
  }

  /// Attaches to the app to measure, after closing the connection before;
  /// detaches when none runs.
  Future<void> _attachToApp() async {
    final attach = _attaches.start();
    await _close();
    if (!ref.mounted || !_attaches.holds(attach)) return;
    state = const PerformanceState();
    final target = _target;
    final root = ref.read(openProjectPath);
    if (target == null || root == null) return;
    final PerformanceMonitor monitor;
    try {
      monitor = await ref.read(performanceConnectorProvider)(target.uri, root);
    } on IOException catch (e) {
      _logger.warning('Performance not attached to ${target.uri}: $e');
      return;
    }
    if (!ref.mounted || !_attaches.holds(attach)) {
      await monitor.dispose();
      return;
    }
    _monitor = monitor;
    _subscriptions.addAll([
      monitor.frames.listen(_onFrame),
      monitor.rebuilds.listen(_onRebuilds),
    ]);
    state = PerformanceState(isAttached: true, countsRebuilds: target.isDebug);
  }

  /// Closes the connection, leaving the app running.
  Future<void> _close() async {
    final monitor = _monitor;
    _monitor = null;
    _forgetPending();
    // Taken before any wait: a newer attach may close, too, meanwhile
    final subscriptions = [..._subscriptions];
    _subscriptions.clear();
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    await monitor?.dispose();
  }

  /// Drops what was recorded and not shown yet.
  void _forgetPending() {
    _publish.cancel();
    _pending.clear();
    _rebuilt.clear();
  }

  /// Records [frame] with the widgets rebuilt for it.
  void _onFrame(AppFrame frame) {
    if (!state.isRecording) return;
    _pending.add(frame.withRebuilt(_rebuilt.remove(frame.number) ?? const []));
    _publish.run(_show);
  }

  /// Keeps the widgets rebuilt for a frame until the frame is told.
  void _onRebuilds(FrameRebuilds rebuilds) {
    if (!state.isRecording) return;
    _rebuilt[rebuilds.number] = rebuilds.rebuilt;
    // A frame the app never tells leaves its widgets behind
    if (_rebuilt.length > AppMetric.performanceFramesMax) {
      _rebuilt.remove(_rebuilt.keys.first);
    }
  }

  /// Shows the frames recorded, the last ones only.
  void _show() {
    _publish.cancel();
    if (_pending.isEmpty) return;
    final frames = [...state.frames, ..._pending];
    _pending.clear();
    final extra = frames.length - AppMetric.performanceFramesMax;
    state = state.copyWith(frames: extra > 0 ? frames.sublist(extra) : frames);
  }
}
