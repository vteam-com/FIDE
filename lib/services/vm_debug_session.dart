import 'dart:async';
import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/breakpoints.dart';
import 'package:fide/models/debug_event.dart';
import 'package:fide/models/debug_frame.dart';
import 'package:fide/models/debug_step.dart';
import 'package:fide/models/debug_variable.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/debug_session.dart';
import 'package:fide/services/debug_values.dart';
import 'package:logging/logging.dart';
import 'package:vm_service/vm_service.dart' as vm;
import 'package:vm_service/vm_service_io.dart';

/// A [DebugSession] on the VM service of an app `flutter run` debugs: its
/// isolates, each given the breakpoints (those started by a hot restart
/// too), pausing on the exceptions nothing catches.
///
/// One isolate is paused at a time, the one the stack, variables, steps
/// and evaluations apply to; pausing asks the first isolate, the app's
/// own.
class VmDebugSession implements DebugSession {
  VmDebugSession._(this._service);

  static final Logger _logger = Logger('VmDebugSession');

  /// Why each kind of pause event paused the app.
  static const Map<String, String> _pauseReasons = {
    vm.EventKind.kPauseBreakpoint: AppStrings.debugPausedOnBreakpoint,
    vm.EventKind.kPauseException: AppStrings.debugPausedOnException,
    vm.EventKind.kPauseInterrupted: AppStrings.debugPaused,
    vm.EventKind.kPausePostRequest: AppStrings.debugPaused,
  };

  /// The scheme of a script on disk.
  static const String _fileScheme = 'file';

  final vm.VmService _service;

  final StreamController<DebugEvent> _events =
      StreamController<DebugEvent>.broadcast();

  final List<StreamSubscription<vm.Event>> _subscriptions = [];

  /// The isolates running, in the order they started.
  final Set<String> _isolates = {};

  /// The isolate paused, which the stack and steps apply to.
  String? _paused;

  /// The stack of [_paused], as last read.
  vm.Stack? _stack;

  Breakpoints _breakpoints = const Breakpoints();

  /// The ids of the breakpoints added to each isolate.
  final Map<String, List<String>> _breakpointIds = {};

  /// The script URI of each file given a breakpoint, by path.
  final Map<String, String> _scriptUris = {};

  /// The file of each script of the stack, by its URI; null for a script
  /// with no file, such as the SDK's.
  final Map<String, String?> _scriptPaths = {};

  /// The breakpoints being applied, so the next waits for them.
  Future<void> _applying = Future.value();

  /// Connects to the VM service at [uri], a `ws://` address.
  /// Throws an [IOException] when the app can't be reached.
  static Future<VmDebugSession> connect(String uri) async {
    final session = VmDebugSession._(await vmServiceConnectUri(uri));
    await _guarded(session._start, null);
    return session;
  }

  @override
  Stream<DebugEvent> get events => _events.stream;

  @override
  Future<List<DebugVariable>> children(String objectId) async {
    final isolate = _paused;
    if (isolate == null) return const [];
    return _guarded(() async {
      final object = await _service.getObject(
        isolate,
        objectId,
        count: AppMetric.debugChildrenMax,
      );
      return DebugValues.childrenOf(object);
    }, const []);
  }

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _service.dispose();
    // Not awaited: a listener paused would never let the close end
    if (!_events.isClosed) unawaited(_events.close());
  }

  @override
  Future<DebugVariable> evaluate(int frameIndex, String expression) async {
    final isolate = _paused;
    if (isolate == null) {
      return DebugVariable(expression, DebugValues.unavailable);
    }
    try {
      final result = await _service.evaluateInFrame(
        isolate,
        frameIndex,
        expression,
      );
      return DebugValues.variable(expression, result);
    } on vm.RPCError catch (e) {
      return DebugVariable(expression, e.details ?? e.message);
    }
  }

  @override
  Future<List<DebugFrame>> frames() async {
    final isolate = _paused;
    if (isolate == null) return const [];
    return _guarded(() async {
      final stack = _stack = await _service.getStack(
        isolate,
        limit: AppMetric.debugStackFramesMax,
      );
      final frames = stack.frames ?? const <vm.Frame>[];
      await _resolveScripts(isolate, frames);
      return [for (final frame in frames) _frameOf(frame)];
    }, const []);
  }

  @override
  Future<void> pause() async {
    final isolate = _isolates.firstOrNull;
    if (isolate != null) await _guarded(() => _service.pause(isolate), null);
  }

  @override
  Future<void> resume(DebugStep step) async {
    final isolate = _paused;
    if (isolate == null) return;
    await _guarded(
      () => _service.resume(
        isolate,
        step: switch (step) {
          DebugStep.resume => null,
          DebugStep.over => vm.StepOption.kOver,
          DebugStep.into => vm.StepOption.kInto,
          DebugStep.out => vm.StepOption.kOut,
        },
      ),
      null,
    );
  }

  @override
  Future<void> setBreakpoints(Breakpoints breakpoints) {
    _breakpoints = breakpoints;
    return _applying = _applying.then((_) async {
      for (final isolate in _isolates.toList()) {
        await _applyBreakpoints(isolate);
      }
    });
  }

  @override
  Future<List<DebugVariable>> variables(int frameIndex) async {
    final frame = _stack?.frames?.elementAtOrNull(frameIndex);
    return [
      for (final variable in frame?.vars ?? const <vm.BoundVariable>[])
        DebugValues.variable(variable.name ?? '', variable.value),
    ];
  }

  /// What [call] returns, or [fallback] when the VM refuses it, as it
  /// does once the isolate resumed or exited meanwhile.
  static Future<T> _guarded<T>(Future<T> Function() call, T fallback) async {
    try {
      return await call();
    } on vm.RPCError catch (e) {
      _logger.fine('VM service refused: ${e.message}');
    } on vm.SentinelException catch (e) {
      _logger.fine('Isolate gone: $e');
    }
    return fallback;
  }

  /// Gives isolate [id] the breakpoints and the exceptions to pause on,
  /// and reports it paused when it already is.
  Future<void> _addIsolate(String id) async {
    _isolates.add(id);
    try {
      await _service.setIsolatePauseMode(
        id,
        exceptionPauseMode: vm.ExceptionPauseMode.kUnhandled,
      );
      await _applyBreakpoints(id);
      final kind = (await _service.getIsolate(id)).pauseEvent?.kind;
      if (_pauseReasons[kind] case final reason?) _pausedAt(id, reason);
    } on vm.RPCError catch (e) {
      _logger.fine('Isolate $id not ready: ${e.message}');
    } on vm.SentinelException catch (e) {
      _logger.fine('Isolate $id gone: $e');
    }
  }

  /// Replaces the breakpoints of [isolate] with [_breakpoints]; a line
  /// with no code, which the VM refuses, is left without.
  Future<void> _applyBreakpoints(String isolate) async {
    for (final id in _breakpointIds.remove(isolate) ?? const <String>[]) {
      await _service.removeBreakpoint(isolate, id).catchError((Object e) {
        _logger.fine('Breakpoint $id already gone: $e');
        return vm.Success();
      });
    }
    final ids = _breakpointIds[isolate] = [];
    for (final SourceLocation(:path, :line) in _breakpoints.all) {
      try {
        final uri = await _scriptUriOf(isolate, path);
        final breakpoint = await _service.addBreakpointWithScriptUri(
          isolate,
          uri,
          line,
        );
        if (breakpoint.id case final id?) ids.add(id);
      } on vm.RPCError catch (e) {
        _logger.fine('No breakpoint at $path:$line: ${e.message}');
      }
    }
  }

  /// The frame [frame] of the stack, named after its function.
  DebugFrame _frameOf(vm.Frame frame) {
    if (frame.kind == vm.FrameKind.kAsyncSuspensionMarker) {
      return const DebugFrame(AppStrings.debugAsyncGap);
    }
    final location = frame.location;
    final path = _scriptPaths[location?.script?.uri];
    final line = location?.line;
    return DebugFrame(
      _nameOf(frame.function) ?? frame.code?.name ?? DebugValues.unavailable,
      location: path == null || line == null
          ? null
          : SourceLocation(path, line, column: location?.column ?? 1),
    );
  }

  /// [function]'s name after its class's or enclosing function's.
  static String? _nameOf(vm.FuncRef? function) {
    final name = function?.name;
    if (name == null) return null;
    return switch (function?.owner) {
      final vm.ClassRef owner => '${owner.name}.$name',
      final vm.FuncRef owner => '${_nameOf(owner)}.$name',
      _ => name,
    };
  }

  /// Handles a pause or a resume of an isolate.
  void _onDebugEvent(vm.Event event) {
    final isolate = event.isolate?.id;
    if (isolate == null) return;
    if (_pauseReasons[event.kind] case final reason?) {
      _pausedAt(isolate, reason);
    } else if (event.kind == vm.EventKind.kResume && isolate == _paused) {
      _resumed();
    }
  }

  /// Handles an isolate starting, as a hot restart's does, or exiting.
  void _onIsolateEvent(vm.Event event) {
    final isolate = event.isolate?.id;
    if (isolate == null) return;
    switch (event.kind) {
      case vm.EventKind.kIsolateRunnable:
        unawaited(_addIsolate(isolate));
      case vm.EventKind.kIsolateExit:
        _isolates.remove(isolate);
        _breakpointIds.remove(isolate);
        if (isolate == _paused) _resumed();
    }
  }

  /// Notes [isolate] paused for [reason] and reports it.
  void _pausedAt(String isolate, String reason) {
    _paused = isolate;
    _stack = null;
    if (!_events.isClosed) _events.add(DebugEvent.paused(reason));
  }

  /// Reads the files of the scripts [frames] are in, those not read yet.
  Future<void> _resolveScripts(String isolate, List<vm.Frame> frames) async {
    final uris = {
      for (final frame in frames)
        if (frame.location?.script?.uri case final uri?)
          if (!_scriptPaths.containsKey(uri)) uri,
    }.toList();
    if (uris.isEmpty) return;
    final resolved = await _service.lookupResolvedPackageUris(isolate, uris);
    for (final (index, uri) in uris.indexed) {
      final file = Uri.tryParse(resolved.uris?.elementAtOrNull(index) ?? '');
      _scriptPaths[uri] = file?.scheme == _fileScheme
          ? file!.toFilePath()
          : null;
    }
  }

  /// Notes the paused isolate running again and reports it.
  void _resumed() {
    _paused = null;
    _stack = null;
    if (!_events.isClosed) _events.add(const DebugEvent.resumed());
  }

  /// The URI the VM knows the file at [path] by: its `package:` URI when
  /// it is in a package's `lib`, else its file URI.
  Future<String> _scriptUriOf(String isolate, String path) async {
    if (_scriptUris[path] case final known?) return known;
    final file = Uri.file(path).toString();
    final found = await _service.lookupPackageUris(isolate, [file]);
    return _scriptUris[path] = found.uris?.firstOrNull ?? file;
  }

  /// Listens to the isolates and their pauses, and takes in those running.
  Future<void> _start() async {
    _subscriptions
      ..add(_service.onDebugEvent.listen(_onDebugEvent))
      ..add(_service.onIsolateEvent.listen(_onIsolateEvent));
    unawaited(
      _service.onDone.then((_) {
        if (!_events.isClosed) unawaited(_events.close());
      }),
    );
    await Future.wait([
      _service.streamListen(vm.EventStreams.kDebug),
      _service.streamListen(vm.EventStreams.kIsolate),
    ]);
    final machine = await _service.getVM();
    for (final isolate in machine.isolates ?? const <vm.IsolateRef>[]) {
      if (isolate.id case final id?) await _addIsolate(id);
    }
  }
}
