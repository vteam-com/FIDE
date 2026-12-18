import 'dart:async';

import 'package:fide/models/inspector_node.dart';
import 'package:fide/models/widget_details.dart';
import 'package:fide/services/inspector_json.dart';
import 'package:fide/services/widget_inspector.dart';
import 'package:flutter/widgets.dart' show WidgetInspectorServiceExtensions;
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:vm_service/vm_service.dart' as vm;
import 'package:vm_service/vm_service_io.dart';

/// A [WidgetInspector] on the VM service of an app `flutter run` debugs,
/// through the `ext.flutter.inspector.*` extensions Flutter registers in
/// debug mode, as DevTools reads them; the project's folder is the app's
/// pub root, so the tree holds the widgets its code creates.
///
/// Its own connection, beside the debugger's, so the inspector and the
/// debugger never wait on each other.
class VmWidgetInspector implements WidgetInspector {
  VmWidgetInspector._(this._service, this._projectRoot);

  static final Logger _logger = Logger('VmWidgetInspector');

  /// The start of every inspector extension's name.
  static const String _prefix = 'ext.flutter.inspector.';

  /// The object group of the details read, released before the next.
  static const String _detailsGroup = 'fide.details';

  /// The object group of the widget picked in the app.
  static const String _selectionGroup = 'fide.selection';

  /// The start of the object group of each tree read, numbered.
  static const String _treeGroupPrefix = 'fide.tree.';

  /// How deep the details read go: the widget and its children.
  static const String _detailsDepth = '1';

  /// The extension events telling the widgets may have changed.
  static const Set<String> _changeEvents = {
    'Flutter.Navigation',
    'Flutter.FirstFrame',
  };

  /// The extension event telling an extension's state changed in the
  /// app, and its keys.
  static const String _stateChangedEvent =
      'Flutter.ServiceExtensionStateChanged';
  static const String _extensionKey = 'extension';
  static const String _valueKey = 'value';

  /// The parameter names of the inspector's extensions.
  static const String _argKey = 'arg';
  static const String _enabledKey = 'enabled';
  static const String _fullDetailsKey = 'fullDetails';
  static const String _groupNameKey = 'groupName';
  static const String _idKey = 'id';
  static const String _objectGroupKey = 'objectGroup';
  static const String _subtreeDepthKey = 'subtreeDepth';
  static const String _summaryTreeKey = 'isSummaryTree';
  static const String _withPreviewsKey = 'withPreviews';

  /// The key of an extension's answer.
  static const String _resultKey = 'result';

  /// `true`, as an extension's parameter.
  static final String _yes = true.toString();

  final vm.VmService _service;

  /// The project's folder, the app's pub root.
  final String _projectRoot;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  final StreamController<String> _selections =
      StreamController<String>.broadcast();

  final StreamController<bool> _selectModes =
      StreamController<bool>.broadcast();

  final List<StreamSubscription<vm.Event>> _subscriptions = [];

  /// The isolate running the app's widgets; null until Flutter registers
  /// its inspector there.
  String? _isolate;

  /// How many trees were read, numbering their object groups.
  int _trees = 0;

  /// Connects to the VM service at [uri], a `ws://` address, of the app
  /// built from the project at [projectRoot].
  /// Throws an `IOException` when the app can't be reached.
  static Future<VmWidgetInspector> connect(
    String uri,
    String projectRoot,
  ) async {
    final inspector = VmWidgetInspector._(
      await vmServiceConnectUri(uri),
      projectRoot,
    );
    await _guarded(inspector._start, null);
    return inspector;
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Stream<String> get selections => _selections.stream;

  @override
  Stream<bool> get selectModes => _selectModes.stream;

  @override
  Future<WidgetDetails?> details(String id) async {
    await _call(WidgetInspectorServiceExtensions.disposeGroup.name, {
      _objectGroupKey: _detailsGroup,
    });
    final details = await _call(
      WidgetInspectorServiceExtensions.getDetailsSubtree.name,
      {
        _argKey: id,
        _objectGroupKey: _detailsGroup,
        _subtreeDepthKey: _detailsDepth,
      },
    );
    final layout = await _call(
      WidgetInspectorServiceExtensions.getLayoutExplorerNode.name,
      {
        _idKey: id,
        _groupNameKey: _detailsGroup,
        _subtreeDepthKey: _detailsDepth,
      },
    );
    if (details == null && layout == null) return null;
    return InspectorJson.details(id, details, layout);
  }

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _service.dispose();
    for (final controller in [_changes, _selections, _selectModes]) {
      // Not awaited: a listener paused would never let the close end
      if (!controller.isClosed) unawaited(controller.close());
    }
  }

  @override
  Future<void> select(String id) async {
    await _call(WidgetInspectorServiceExtensions.setSelectionById.name, {
      _argKey: id,
      _objectGroupKey: _treeGroup(_trees),
    });
  }

  @override
  Future<void> setSelectMode({required bool on}) async {
    await _call(WidgetInspectorServiceExtensions.show.name, {
      _enabledKey: on.toString(),
    });
  }

  @override
  Future<InspectorNode?> tree() async {
    final read = ++_trees;
    final root = await _call(
      WidgetInspectorServiceExtensions.getRootWidgetTree.name,
      {
        _groupNameKey: _treeGroup(read),
        _summaryTreeKey: _yes,
        _withPreviewsKey: _yes,
        _fullDetailsKey: _yes,
      },
    );
    // The tree before keeps its widgets' ids until this one holds them
    await _call(WidgetInspectorServiceExtensions.disposeGroup.name, {
      _objectGroupKey: _treeGroup(read - 1),
    });
    return InspectorJson.node(root);
  }

  /// What the inspector extension [name] answers given [args]; null when
  /// the app has no inspector yet or refuses, as it does once the isolate
  /// exited.
  Future<Object?> _call(String name, Map<String, String> args) async {
    final isolate = _isolate;
    if (isolate == null) return null;
    final response = await _guarded(
      () => _service.callServiceExtension(
        '$_prefix$name',
        isolateId: isolate,
        args: args,
      ),
      null,
    );
    return response?.json?[_resultKey];
  }

  /// What [call] returns, or [fallback] when the VM refuses it.
  static Future<T> _guarded<T>(Future<T> Function() call, T fallback) async {
    try {
      return await call();
    } on vm.RPCError catch (e) {
      _logger.fine('Inspector refused: ${e.message}');
    } on vm.SentinelException catch (e) {
      _logger.fine('Isolate gone: $e');
    }
    return fallback;
  }

  /// Whether the extension [name] is the inspector's tree, the last one
  /// Flutter registers among those FIDE uses.
  static bool _isTreeExtension(String? name) =>
      name ==
      '$_prefix${WidgetInspectorServiceExtensions.getRootWidgetTree.name}';

  /// Reads the widget the user picked in the app.
  Future<void> _onDebugEvent(vm.Event event) async {
    if (event.kind != vm.EventKind.kInspect) return;
    if (event.isolate?.id != _isolate) return;
    final picked = await _call(
      WidgetInspectorServiceExtensions.getSelectedSummaryWidget.name,
      {_objectGroupKey: _selectionGroup},
    );
    if (InspectorJson.node(picked)?.id case final id?) {
      if (!_selections.isClosed) _selections.add(id);
    }
  }

  /// Handles a route change or a first frame, and the select mode turned
  /// on or off in the app.
  void _onExtensionEvent(vm.Event event) {
    if (event.isolate?.id != _isolate) return;
    final kind = event.extensionKind;
    if (_changeEvents.contains(kind)) {
      _changed();
    } else if (kind == _stateChangedEvent) {
      final data = event.extensionData?.data ?? const {};
      if (data[_extensionKey] ==
              '$_prefix${WidgetInspectorServiceExtensions.show.name}' &&
          !_selectModes.isClosed) {
        _selectModes.add('${data[_valueKey]}' == _yes);
      }
    }
  }

  /// Handles the inspector registered in an isolate, as a hot restart's,
  /// a hot reload, and the app's isolate exiting.
  void _onIsolateEvent(vm.Event event) {
    final isolate = event.isolate?.id;
    if (isolate == null) return;
    switch (event.kind) {
      case vm.EventKind.kServiceExtensionAdded
          when _isTreeExtension(event.extensionRPC):
        unawaited(_useIsolate(isolate));
      case vm.EventKind.kIsolateReload when isolate == _isolate:
        _changed();
      case vm.EventKind.kIsolateExit when isolate == _isolate:
        _isolate = null;
    }
  }

  /// Tells the widgets may have changed.
  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Listens to the app's isolates and events, and takes the isolate
  /// already running its inspector.
  Future<void> _start() async {
    _subscriptions
      ..add(_service.onIsolateEvent.listen(_onIsolateEvent))
      ..add(_service.onExtensionEvent.listen(_onExtensionEvent))
      ..add(
        _service.onDebugEvent.listen(
          (event) => unawaited(_onDebugEvent(event)),
        ),
      );
    await Future.wait([
      _service.streamListen(vm.EventStreams.kIsolate),
      _service.streamListen(vm.EventStreams.kExtension),
      _service.streamListen(vm.EventStreams.kDebug),
    ]);
    final machine = await _service.getVM();
    for (final ref in machine.isolates ?? const <vm.IsolateRef>[]) {
      final id = ref.id;
      if (id == null) continue;
      final isolate = await _service.getIsolate(id);
      if (isolate.extensionRPCs?.any(_isTreeExtension) ?? false) {
        await _useIsolate(id);
        return;
      }
    }
  }

  /// The object group of tree read [read].
  static String _treeGroup(int read) => '$_treeGroupPrefix$read';

  /// Reads the widgets of isolate [id] from now on, the project's folder
  /// its pub root, and tells they changed.
  Future<void> _useIsolate(String id) async {
    _isolate = id;
    await _call(WidgetInspectorServiceExtensions.addPubRootDirectories.name, {
      '${_argKey}0': p.toUri(_projectRoot).path,
    });
    _changed();
  }
}
