import 'package:flutter/foundation.dart';

/// A property of a widget the inspector shows, such as `padding`.
@immutable
class InspectorProperty {
  /// Creates the property [name] holding [value].
  const InspectorProperty(this.name, this.value);

  /// The property's name.
  final String name;

  /// What it holds, as the app describes it: `EdgeInsets.all(8.0)`.
  final String value;

  @override
  int get hashCode => Object.hash(name, value);

  @override
  bool operator ==(Object other) =>
      other is InspectorProperty && other.name == name && other.value == value;
}
