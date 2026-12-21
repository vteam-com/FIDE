import 'package:fide/widgets/icon_menu_row.dart';
import 'package:material_ui/material_ui.dart';

/// A popup menu entry worth [value], showing an [IconMenuRow] of [icon]
/// and [label]; every menu builds its entries from it.
class IconMenuItem<T> extends PopupMenuItem<T> {
  /// Creates the entry, which can't be picked unless [enabled]; [isError],
  /// [leading], [labelWidget] and [trailing] are passed to its
  /// [IconMenuRow], [width] fixing its width when given, for an entry
  /// that can't report one, such as a path fitting its width.
  IconMenuItem({
    super.key,
    required T super.value,
    super.enabled,
    required IconData? icon,
    required String label,
    bool isError = false,
    Widget? leading,
    Widget? labelWidget,
    Widget? trailing,
    double? width,
  }) : super(
         child: _sized(
           width,
           IconMenuRow(
             icon: icon,
             label: label,
             isError: isError,
             leading: leading,
             labelWidget: labelWidget,
             trailing: trailing,
           ),
         ),
       );

  /// [row] at [width] when given, else as wide as it reports.
  static Widget _sized(double? width, IconMenuRow row) =>
      width == null ? row : SizedBox(width: width, child: row);
}

/// Shows the popup menu of [items] at global [position], completing with
/// the chosen entry's value, or null when dismissed.
Future<T?> showMenuAt<T>(
  BuildContext context,
  Offset position,
  List<PopupMenuEntry<T>> items,
) {
  return showMenu<T>(
    context: context,
    position: RelativeRect.fromLTRB(
      position.dx,
      position.dy,
      position.dx,
      position.dy,
    ),
    items: items,
  );
}

/// Shows the menu of [items] at global [position] and runs the chosen
/// entry's action.
Future<void> showActionMenu(
  BuildContext context,
  Offset position,
  List<PopupMenuEntry<VoidCallback>> items,
) async {
  final action = await showMenuAt(context, position, items);
  action?.call();
}
