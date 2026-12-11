import 'package:fide/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// The one fill of a list entry: [child] filled with
/// [AppTheme.selectedFill] while [selected], else with
/// [AppTheme.hoverFill] while the pointer is over it, so the user sees
/// which entry a button inside it acts on: every `TreeRow`, an entry of a
/// console's filtered output, an app icon slot.
///
/// The fill is painted, not drawn as ink, which the surfaces between the
/// entry and its [Material] would hide.
class HoverFill extends StatefulWidget {
  /// Creates the fill around [child], selected when [selected].
  const HoverFill({super.key, required this.child, this.selected = false});

  /// The content filled.
  final Widget child;

  /// Whether the entry is the current or matching one, filled whether the
  /// pointer is over it or not.
  final bool selected;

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
        color: widget.selected
            ? AppTheme.selectedFill(context)
            : _hovered
            ? AppTheme.hoverFill(context)
            : Colors.transparent,
        child: widget.child,
      ),
    );
  }
}
