import 'package:fide/models/app_frame.dart';
import 'package:fide/models/rebuilt_widget.dart';

/// The widgets rebuilt for the frame [number] of the app.
typedef FrameRebuilds = ({int number, List<RebuiltWidget> rebuilt});

/// A connection to an app debugged or profiled, telling each frame it
/// draws and, debugged, the widgets it rebuilds. Paths are absolute.
abstract interface class PerformanceMonitor {
  /// Each frame the app draws, told a little after it was, without the
  /// widgets rebuilt for it.
  Stream<AppFrame> get frames;

  /// The widgets rebuilt for each frame, while counted; told before the
  /// frame is.
  Stream<FrameRebuilds> get rebuilds;

  /// Starts or stops counting the widgets the app rebuilds, which slows it
  /// a little; does nothing on an app that can't, as one profiled.
  Future<void> countRebuilds({required bool on});

  /// Closes the connection, leaving the app running and counting nothing.
  Future<void> dispose();
}
