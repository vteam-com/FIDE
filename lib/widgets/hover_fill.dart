import 'package:fide/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// [child] filled with [AppTheme.hoverFill] while the pointer is over it,
/// as a list row is, so the user sees which item a button inside it acts
/// on: an entry of a console's filtered output.
class HoverFill extends StatefulWidget {
  /// Creates the fill around [child].
  const HoverFill({super.key, required this.child});

  /// The content filled.
  final Widget child;

  @override
  State<HoverFill> createState() => _HoverFillState();
}

class _HoverFillState extends State<HoverFill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: ColoredBox(
        color: _hovered ? AppTheme.hoverFill(context) : Colors.transparent,
        child: widget.child,
      ),
    );
  }
}
