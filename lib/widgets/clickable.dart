import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// [child] with a pointer cursor that calls [onTap] when clicked and
/// [onDoubleTap] when clicked again quickly; just [child] when both are
/// null. A click calls [onTap] at once, never waiting to tell a double
/// click (a double-tap recognizer would delay every selection), so a
/// double click selects, then opens: one behavior for every target that
/// selects on a click and opens on a double click.
class Clickable extends StatefulWidget {
  /// Makes [child] clickable through [onTap].
  const Clickable({
    super.key,
    required this.child,
    this.onTap,
    this.onDoubleTap,
  });

  /// The widget to click.
  final Widget child;

  /// Called on the second click of a double click.
  final VoidCallback? onDoubleTap;

  /// Called on click, the first of a double click included.
  final VoidCallback? onTap;

  @override
  State<Clickable> createState() => _ClickableState();
}

class _ClickableState extends State<Clickable> {
  /// When the target was last clicked, to tell a double click; null
  /// before, and after a double click.
  DateTime? _lastTap;

  @override
  Widget build(BuildContext context) {
    final Clickable(:onTap, :onDoubleTap, :child) = widget;
    if (onTap == null && onDoubleTap == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onDoubleTap == null ? onTap : _onTap,
        child: child,
      ),
    );
  }

  /// Calls [Clickable.onDoubleTap] when the target was clicked within a
  /// double click's time, else [Clickable.onTap].
  void _onTap() {
    final now = DateTime.now();
    final last = _lastTap;
    final isDoubleClick =
        last != null && now.difference(last) < kDoubleTapTimeout;
    _lastTap = isDoubleClick ? null : now;
    (isDoubleClick ? widget.onDoubleTap : widget.onTap)?.call();
  }
}
