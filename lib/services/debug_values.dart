import 'package:fide/constants/constants.dart';
import 'package:fide/models/debug_variable.dart';
import 'package:vm_service/vm_service.dart' as vm;

/// How the debugger writes what a value holds, read from the VM service.
abstract final class DebugValues {
  /// The kinds of value with nothing to open: their text says it all.
  static const Set<String> _plainKinds = {
    vm.InstanceKind.kNull,
    vm.InstanceKind.kBool,
    vm.InstanceKind.kInt,
    vm.InstanceKind.kDouble,
    vm.InstanceKind.kString,
  };

  /// Written after a text cut short.
  static const String _truncated = '…';

  /// What a value missing from the VM, such as one optimized out, shows.
  static const String unavailable = '<unavailable>';

  /// The variable [name] holding [value], an [vm.InstanceRef], a
  /// [vm.Sentinel] or an error.
  static DebugVariable variable(String name, Object? value) => switch (value) {
    vm.InstanceRef() => DebugVariable(
      name,
      describe(value),
      childrenId: _plainKinds.contains(value.kind) ? null : value.id,
    ),
    vm.Sentinel(:final valueAsString) => DebugVariable(
      name,
      valueAsString ?? unavailable,
    ),
    vm.ErrorRef(:final message) => DebugVariable(name, message ?? unavailable),
    _ => DebugVariable(name, '${value ?? unavailable}'),
  };

  /// What [value] holds: its text for a plain value (a string quoted), its
  /// class and length for a collection, its class otherwise.
  static String describe(vm.InstanceRef value) {
    final text = value.valueAsString;
    final className = value.classRef?.name ?? unavailable;
    return switch (value.kind) {
      vm.InstanceKind.kString =>
        '"$text${value.valueAsStringIsTruncated ?? false ? _truncated : ''}"',
      _ when _plainKinds.contains(value.kind) => text ?? unavailable,
      _ when value.length != null => '$className (${value.length})',
      _ => text ?? className,
    };
  }

  /// The fields, elements or entries of [object], at most
  /// [AppMetric.debugChildrenMax].
  static List<DebugVariable> childrenOf(vm.Obj object) {
    if (object is! vm.Instance) return const [];
    return [
      for (final field in object.fields ?? const <vm.BoundField>[])
        variable('${field.decl?.name ?? field.name}', field.value),
      for (final (index, element)
          in (object.elements ?? const <dynamic>[]).indexed)
        variable('[$index]', element),
      for (final entry in object.associations ?? const <vm.MapAssociation>[])
        variable(_keyOf(entry.key), entry.value),
    ].take(AppMetric.debugChildrenMax).toList();
  }

  /// A map entry's [key], written as its value.
  static String _keyOf(Object? key) =>
      key is vm.InstanceRef ? '[${describe(key)}]' : '[$key]';
}
