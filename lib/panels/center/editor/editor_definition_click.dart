import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// Tells a click going to a definition from any other press on the code:
/// a primary click with the definition key down ([isKeyPressed]), which
/// goes to the definition of the name it puts the caret on, unless it
/// dragged a selection.
class EditorDefinitionClick {
  /// Creates the tracker, reading whether the definition key is down from
  /// [isKeyPressed], the hardware keyboard's by default.
  EditorDefinitionClick({bool Function()? isKeyPressed})
    : _isKeyPressed = isKeyPressed ?? _isPlatformKeyPressed;

  final bool Function() _isKeyPressed;

  /// Whether the press under way is a click going to a definition.
  bool _isDefinitionClick = false;

  /// Whether the key that makes a click go to the definition is down: ⌘
  /// on macOS, Ctrl elsewhere, as in VS Code.
  static bool _isPlatformKeyPressed() =>
      defaultTargetPlatform == TargetPlatform.macOS
      ? HardwareKeyboard.instance.isMetaPressed
      : HardwareKeyboard.instance.isControlPressed;

  /// Notes whether [event] starts a click going to a definition.
  void down(PointerDownEvent event) {
    _isDefinitionClick = event.buttons == kPrimaryButton && _isKeyPressed();
  }

  /// Whether the press ending now goes to the definition at the caret: it
  /// started as a click going to one and left the selection
  /// [isSelectionCollapsed], so a drag selecting text doesn't.
  bool up({required bool isSelectionCollapsed}) {
    final goes = _isDefinitionClick && isSelectionCollapsed;
    _isDefinitionClick = false;
    return goes;
  }
}
