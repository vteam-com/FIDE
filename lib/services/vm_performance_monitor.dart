import 'dart:async';

import 'package:fide/models/app_frame.dart';
import 'package:fide/services/performance_json.dart';
import 'package:fide/services/performance_monitor.dart';
import 'package:fide/services/subscriptions.dart';
import 'package:fide/services/vm_guard.dart';
import 'package:fide/services/vm_inspector_extensions.dart';
import 'package:flutter/widgets.dart' show WidgetInspectorServiceExtensions;
import 'package:logging/logging.dart';
import 'package:vm_service/vm_service.dart' as vm;
import 'package:vm_service/vm_service_io.dart';

/// A [PerformanceMonitor] on the VM service of an app `flutter run`
/// debugs or profiles: Flutter posts an event for each frame drawn in
/// both modes, and, debugged and asked to, one for the widgets rebuilt.
///
/// Its own connection, beside the debugger's and the inspector's, so none
/// waits on another.
class VmPerformanceMonitor implements PerformanceMonitor {
  VmPerformanceMonitor._(this._service, this._projectRoot)
    : _inspector = VmInspectorExtensions(_service, _logger);

  static final Logger _logger = Logger('VmPerformanceMonitor');

  /// Turns the count of the widgets rebuilt on or off.
  static const WidgetInspectorServiceExtensions _track =
      WidgetInspectorServiceExtensions.trackRebuildDirtyWidgets;

  /// The event telling a frame drawn.
  static const String _frameEvent = 'Flutter.Frame';

  /// The event telling the widgets rebuilt for a frame.
  static const String _rebuiltEvent = 'Flutter.RebuiltWidgets';

  final vm.VmService _service;

  final VmInspectorExtensions _inspector;

  /// The project's folder.
  final String _projectRoot;

  final StreamController<AppFrame> _frames =
      StreamController<AppFrame>.broadcast();

  final StreamController<FrameRebuilds> _rebuilds =
      StreamController<FrameRebuilds>.broadcast();

  final List<StreamSubscription<vm.Event>> _subscriptions = [];

  /// Whether the widgets rebuilt are to be counted, in the isolate a hot
  /// restart starts too.
  bool _isCounting = false;

  /// The isolate counting the widgets it rebuilds, once it does: the
  /// rebuild of the whole app that starts the count is left out.
  String? _counting;

  /// The places the app named, by its ids.
  WidgetPlaces _places = {};

  /// Connects to the VM service at [uri], a `ws://` address, of the app
  /// built from the project at [projectRoot].
  /// Throws an `IOException` when the app can't be reached.
  static Future<VmPerformanceMonitor> connect(
    String uri,
    String projectRoot,
  ) async {
    final monitor = VmPerformanceMonitor._(
      await vmServiceConnectUri(uri),
      projectRoot,
    );
    await vmGuarded(_logger, monitor._start, null);
    return monitor;
  }

  @override
  Stream<AppFrame> get frames => _frames.stream;

  @override
  Stream<FrameRebuilds> get rebuilds => _rebuilds.stream;

  @override
  Future<void> countRebuilds({required bool on}) async {
    _isCounting = on;
    _counting = null;
    for (final isolate in await _inspector.isolatesWith(_track)) {
      await _count(isolate, on: on);
    }
  }

  @override
  Future<void> dispose() async {
    if (_isCounting) await countRebuilds(on: false);
    await _subscriptions.cancelAll();
    await _service.dispose();
    // Not awaited: a listener paused would never let the close end
    unawaited(_frames.close());
    unawaited(_rebuilds.close());
  }

  /// Starts or stops counting the widgets [isolate] rebuilds, reading
  /// first the places it named before, which it names once.
  Future<void> _count(String isolate, {required bool on}) async {
    if (on) {
      await _inspector.useProject(isolate, _projectRoot);
      _places = PerformanceJson.places(
        await _inspector.call(
          WidgetInspectorServiceExtensions.widgetLocationIdMap,
          isolate,
        ),
      );
    }
    await _inspector.call(_track, isolate, {
      VmInspectorExtensions.enabledKey: '$on',
    });
    // Turned off, or on again, meanwhile
    if (on && _isCounting) _counting = isolate;
  }

  /// Tells the frame drawn or the widgets rebuilt [event] is about.
  void _onExtensionEvent(vm.Event event) {
    final data = event.extensionData?.data;
    if (data == null) return;
    switch (event.extensionKind) {
      case _frameEvent:
        final frame = PerformanceJson.frame(data);
        if (frame != null && !_frames.isClosed) _frames.add(frame);
      case _rebuiltEvent:
        _places.addAll(PerformanceJson.newPlaces(data));
        final number = PerformanceJson.frameNumberOf(data);
        if (number == null ||
            event.isolate?.id != _counting ||
            _rebuilds.isClosed) {
          return;
        }
        _rebuilds.add((
          number: number,
          rebuilt: PerformanceJson.rebuilt(data, _places),
        ));
    }
  }

  /// Counts the widgets of the isolate a hot restart started, once it can.
  void _onIsolateEvent(vm.Event event) {
    final isolate = event.isolate?.id;
    if (_isCounting &&
        isolate != null &&
        event.kind == vm.EventKind.kServiceExtensionAdded &&
        event.extensionRPC == VmInspectorExtensions.nameOf(_track)) {
      unawaited(_count(isolate, on: true));
    }
  }

  /// Listens to the app's frames and isolates.
  Future<void> _start() async {
    _subscriptions
      ..add(_service.onExtensionEvent.listen(_onExtensionEvent))
      ..add(_service.onIsolateEvent.listen(_onIsolateEvent));
    await Future.wait([
      _service.streamListen(vm.EventStreams.kExtension),
      _service.streamListen(vm.EventStreams.kIsolate),
    ]);
  }
}
