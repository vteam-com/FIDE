import 'dart:async';

import 'package:flutter/foundation.dart';

/// The file of the architecture graph under the pointer, null for none,
/// fed the boxes' hover events through [onHover]; only the graph listens,
/// so hovering rebuilds nothing around it.
class ArchitectureHover extends ValueNotifier<String?> {
  /// Starts with no file hovered.
  ArchitectureHover() : super(null);

  /// The file the pointer is in as the hover events come, handed to
  /// [value] once they are all in.
  String? _pointed;

  /// Whether [dispose] ran, after which [value] is no longer set.
  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  /// Focuses [file] while the pointer is inside it, and lets go of it
  /// when the pointer leaves it.
  void onHover(String file, bool isInside) {
    if (isInside) {
      _pointed = file;
    } else if (_pointed == file) {
      _pointed = null;
    }
    // Moving from one file to the next leaves one and enters the other in
    // a row: focus the next file at once, not nothing in between
    scheduleMicrotask(() {
      if (!_isDisposed) value = _pointed;
    });
  }
}
