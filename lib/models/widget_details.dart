import 'package:fide/models/inspector_property.dart';
import 'package:flutter/foundation.dart';

/// What the inspector reads of one widget: its properties and how it is
/// laid out.
@immutable
class WidgetDetails {
  /// Creates the details of the widget [id]: its [properties], its
  /// render box's [width] and [height] within its [constraints], and the
  /// [flexFactor] and [flexFit] a `Row` or `Column` gives it.
  const WidgetDetails({
    required this.id,
    this.properties = const [],
    this.width,
    this.height,
    this.constraints,
    this.flexFactor,
    this.flexFit,
  });

  /// The constraints its parent gives it, as the app writes them:
  /// `BoxConstraints(w=390.0, 0.0<=h<=Infinity)`; null when not laid out.
  final String? constraints;

  /// How the `Row` or `Column` holding it fills its room: `tight` or
  /// `loose`; null outside one.
  final String? flexFit;

  /// The share of its `Row` or `Column`'s free room it takes; null
  /// outside one, 0 for a child that takes none.
  final int? flexFactor;

  /// Its height in logical pixels; null when not laid out or not a box.
  final double? height;

  /// The widget's id.
  final String id;

  /// Its properties, in the order the widget lists them.
  final List<InspectorProperty> properties;

  /// Its width in logical pixels; null when not laid out or not a box.
  final double? width;

  @override
  int get hashCode => Object.hash(
    id,
    Object.hashAll(properties),
    width,
    height,
    constraints,
    flexFactor,
    flexFit,
  );

  @override
  bool operator ==(Object other) =>
      other is WidgetDetails &&
      other.id == id &&
      listEquals(other.properties, properties) &&
      other.width == width &&
      other.height == height &&
      other.constraints == constraints &&
      other.flexFactor == flexFactor &&
      other.flexFit == flexFit;
}
