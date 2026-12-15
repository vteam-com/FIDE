import 'package:fide/models/source_location.dart';

/// One frame of a paused app's stack: the function it is in and where.
class DebugFrame {
  /// Creates the frame of [name], at [location] when its file is known.
  const DebugFrame(this.name, {this.location});

  /// Where the frame is, in a file of the project or of a package; null
  /// when its code has no file, such as the SDK's native code.
  final SourceLocation? location;

  /// The function, such as `CounterState.increment`.
  final String name;
}
