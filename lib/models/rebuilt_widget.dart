import 'package:fide/models/source_location.dart';
import 'package:flutter/foundation.dart';

/// The widgets one place of the code creates, rebuilt [count] times.
@immutable
class RebuiltWidget {
  /// Creates the rebuilds of the widgets [name] created at [location].
  const RebuiltWidget({
    required this.name,
    required this.location,
    required this.count,
  });

  /// How many times they were rebuilt.
  final int count;

  /// Where the code creates them, its path absolute.
  final SourceLocation location;

  /// Their class, such as `Text`.
  final String name;

  @override
  int get hashCode => Object.hash(name, location, count);

  @override
  bool operator ==(Object other) =>
      other is RebuiltWidget &&
      other.name == name &&
      other.location == location &&
      other.count == count;

  /// The rebuilds of [frames] summed per place, the most rebuilt first,
  /// then in the order of the code.
  static List<RebuiltWidget> total(Iterable<List<RebuiltWidget>> frames) {
    final byPlace = <SourceLocation, RebuiltWidget>{};
    for (final widget in frames.expand((widgets) => widgets)) {
      byPlace[widget.location] = RebuiltWidget(
        name: widget.name,
        location: widget.location,
        count: widget.count + (byPlace[widget.location]?.count ?? 0),
      );
    }
    return byPlace.values.toList()..sort((a, b) {
      final byCount = b.count - a.count;
      return byCount != 0 ? byCount : a.location.compareTo(b.location);
    });
  }
}
