import 'package:fide/constants/constants.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// [child] with a pointer cursor that calls [onTap] when clicked and
/// [onDoubleTap] when clicked again quickly; just [child] when both are
/// null. A click calls [onTap] at once, never waiting to tell a double
/// click (a double-tap recognizer would delay every selection), so a
/// double click selects, then opens: one behavior for every target that
/// selects on a click and opens on a double click.
///
/// It takes the keyboard's focus, outlined then, where Space clicks it and
/// Enter opens it, clicking it when it doesn't open; a screen reader reads
/// it as a button.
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

  /// Whether the target has the focus and shows it, as the keyboard moved
  /// it there.
  bool _showsFocus = false;

  @override
  Widget build(BuildContext context) {
    final Clickable(:onTap, :onDoubleTap, :child) = widget;
    if (onTap == null && onDoubleTap == null) return child;
    return CallbackShortcuts(
      bindings: {AppShortcut.press: _press, AppShortcut.submit: _open},
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (shows) => setState(() => _showsFocus = shows),
        child: Semantics(
          button: true,
          child: GestureDetector(
            onTap: onDoubleTap == null ? onTap : _onTap,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: AppRadius.box,
                border: _showsFocus
                    ? Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: AppBorderWidth.medium,
                      )
                    : null,
              ),
              child: child,
            ),
          ),
        ),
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

  /// Selects the target, then opens it, as a double click and Enter do.
  void _open() {
    widget.onTap?.call();
    widget.onDoubleTap?.call();
  }

  /// Clicks the target, as Space does.
  void _press() => (widget.onTap ?? widget.onDoubleTap)?.call();
}
