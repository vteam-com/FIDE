import 'package:flutter/gestures.dart';

/// Tells a click on the gutter's line numbers, which toggles a breakpoint
/// on its line, from any other press: a primary click that started and
/// ended there without dragging.
class EditorGutterClick {
  /// Where the press under way started, while it is a primary one.
  Offset? _down;

  /// Notes where [event] presses, when it is a primary click.
  void down(PointerDownEvent event) {
    _down = event.buttons == kPrimaryButton ? event.localPosition : null;
  }

  /// Whether the press [event] ends was a click on the line numbers, as
  /// wide as [numbersWidth] from the editor's start.
  bool up(PointerUpEvent event, {required double numbersWidth}) {
    final down = _down;
    _down = null;
    return down != null &&
        down.dx < numbersWidth &&
        event.localPosition.dx < numbersWidth &&
        (event.localPosition - down).distance < kTouchSlop;
  }
}
