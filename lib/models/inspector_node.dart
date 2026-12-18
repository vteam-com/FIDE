import 'package:fide/models/source_location.dart';
import 'package:flutter/foundation.dart';

/// A widget of the app debugged, as the widget inspector shows it: one of
/// the widgets the project's code creates, with those it holds.
@immutable
class InspectorNode {
  /// Creates the widget [type], known to the app as [id], created at
  /// [location], showing [text] when it draws one, holding [children].
  const InspectorNode({
    required this.id,
    required this.type,
    this.location,
    this.text,
    this.children = const [],
  });

  /// The widgets it holds that the project's code creates, in order.
  final List<InspectorNode> children;

  /// The app's id of the widget's element, which the inspector's
  /// requests name it by.
  final String id;

  /// Where the project's code creates the widget; null when unknown, as
  /// for the root.
  final SourceLocation? location;

  /// The text the widget draws, such as a `Text`'s; null when none.
  final String? text;

  /// The widget's class, such as `Padding`.
  final String type;

  @override
  int get hashCode =>
      Object.hash(id, type, location, text, Object.hashAll(children));

  /// This node and every node under it, each before its children.
  Iterable<InspectorNode> get all sync* {
    yield this;
    for (final child in children) {
      yield* child.all;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is InspectorNode &&
      other.id == id &&
      other.type == type &&
      other.location == location &&
      other.text == text &&
      listEquals(other.children, children);
}
