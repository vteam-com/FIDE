import 'package:fide/constants/app_strings.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:material_ui/material_ui.dart';

/// A button opening a menu under it: by default the vertical three-dot
/// button of a row, opening its context menu, named More Actions on hover
/// and focus; given an [icon] and [tooltip], a menu of actions sharing one
/// verb, such as a file's copies. A [CompactIconButton], as every row
/// action is.
class MoreMenuButton extends StatelessWidget {
  /// Creates a button calling [onPressed] with the global position the
  /// menu opens at.
  const MoreMenuButton({
    super.key,
    required this.onPressed,
    this.icon = Icons.more_vert,
    this.tooltip = AppStrings.moreActions,
  });

  /// The button's glyph.
  final IconData icon;

  /// Opens the menu at the given global position.
  final ValueChanged<Offset> onPressed;

  /// The button's name on hover and focus.
  final String tooltip;

  @override
  Widget build(BuildContext context) => CompactIconButton(
    icon: icon,
    tooltip: tooltip,
    onPressed: () => onPressed(_menuPosition(context)),
  );

  /// Where the menu opens: under the button, at its start.
  static Offset _menuPosition(BuildContext context) {
    final box = context.findRenderObject();
    return box is RenderBox
        ? box.localToGlobal(box.size.bottomLeft(Offset.zero))
        : Offset.zero;
  }
}
