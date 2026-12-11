import 'package:fide/constants/app_strings.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:material_ui/material_ui.dart';

/// The vertical three-dot button of a row, opening its context menu under
/// the button: a [CompactIconButton] named More Actions on hover and
/// focus, as every row action is.
class MoreMenuButton extends StatelessWidget {
  /// Creates a button calling [onPressed] with the global position the
  /// menu opens at.
  const MoreMenuButton({super.key, required this.onPressed});

  /// Opens the menu at the given global position.
  final ValueChanged<Offset> onPressed;

  @override
  Widget build(BuildContext context) => CompactIconButton(
    icon: Icons.more_vert,
    tooltip: AppStrings.moreActions,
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
