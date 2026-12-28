import 'package:fide/services/vm_guard.dart';
import 'package:flutter/widgets.dart' show WidgetInspectorServiceExtensions;
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:vm_service/vm_service.dart' as vm;

/// Calls the `ext.flutter.inspector.*` extensions Flutter registers in an
/// app in debug mode, over the app's VM service.
class VmInspectorExtensions {
  /// Creates the calls over [_service], refusals logged to [_logger].
  const VmInspectorExtensions(this._service, this._logger);

  /// The parameter turning an extension on or off.
  static const String enabledKey = 'enabled';

  /// The start of every extension's name.
  static const String _prefix = 'ext.flutter.inspector.';

  /// The parameter naming the first pub root.
  static const String _firstRootKey = 'arg0';

  /// The key of an extension's answer.
  static const String _resultKey = 'result';

  final Logger _logger;

  final vm.VmService _service;

  /// The full name of [extension], as the app registers it.
  static String nameOf(WidgetInspectorServiceExtensions extension) =>
      '$_prefix${extension.name}';

  /// What [extension] of [isolate] answers given [args]; null when the
  /// app refuses, as it does once the isolate exited.
  Future<Object?> call(
    WidgetInspectorServiceExtensions extension,
    String isolate, [
    Map<String, String> args = const {},
  ]) async {
    final response = await vmGuarded(
      _logger,
      () => _service.callServiceExtension(
        nameOf(extension),
        isolateId: isolate,
        args: args,
      ),
      null,
    );
    return response?.json?[_resultKey];
  }

  /// The isolates that registered [extension], in the VM's order.
  Future<List<String>> isolatesWith(
    WidgetInspectorServiceExtensions extension,
  ) => vmGuarded(_logger, () async {
    final machine = await _service.getVM();
    final name = nameOf(extension);
    return [
      for (final ref in machine.isolates ?? const <vm.IsolateRef>[])
        if (ref.id case final id?)
          if ((await _service.getIsolate(id)).extensionRPCs?.contains(name) ??
              false)
            id,
    ];
  }, const []);

  /// Makes the project's folder [projectRoot] a pub root of [isolate], so
  /// the widgets its code creates are told from the others.
  Future<void> useProject(String isolate, String projectRoot) => call(
    WidgetInspectorServiceExtensions.addPubRootDirectories,
    isolate,
    {_firstRootKey: p.toUri(projectRoot).path},
  );
}
