import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:flutter/foundation.dart';

/// A frame the app run drew: how long building and rastering it took, and
/// the widgets rebuilt for it.
@immutable
class AppFrame {
  /// Creates the frame [number].
  const AppFrame({
    required this.number,
    required this.build,
    required this.raster,
    this.rebuilt = const [],
  });

  /// Time the UI thread took: building, laying out and painting widgets.
  final Duration build;

  /// The app's number of the frame.
  final int number;

  /// Time the raster thread took to draw what was painted.
  final Duration raster;

  /// The widgets of the project rebuilt for the frame.
  final List<RebuiltWidget> rebuilt;

  @override
  int get hashCode => Object.hash(number, build, raster);

  /// Whether the frame missed a 60 Hz display's next refresh, the two
  /// threads working side by side.
  bool get isSlow => longest > AppDuration.frameBudget;

  /// Time of the slower thread, which holds up the display.
  Duration get longest => build > raster ? build : raster;

  @override
  bool operator ==(Object other) =>
      other is AppFrame &&
      other.number == number &&
      other.build == build &&
      other.raster == raster &&
      listEquals(other.rebuilt, rebuilt);

  /// This frame with the widgets [rebuilt] for it.
  AppFrame withRebuilt(List<RebuiltWidget> rebuilt) =>
      AppFrame(number: number, build: build, raster: raster, rebuilt: rebuilt);
}
