import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:material_ui/material_ui.dart';

/// A "pick one" menu: the current value [label] then a drop-down arrow,
/// opening under it the entries [itemBuilder] builds and calling
/// [onSelected] with the one picked.
///
/// Every pick-one menu (the project, the open file, the AI action) is one,
/// so they all look, open and highlight alike.
class DropdownMenuButton<T> extends StatelessWidget {
  /// Creates the menu showing [label].
  const DropdownMenuButton({
    super.key,
    required this.label,
    required this.itemBuilder,
    required this.onSelected,
    this.initialValue,
    this.tooltip,
  });

  /// Creates the menu picking one of [values], [selected] checked among
  /// them and named as the current value, each entry named by [labelOf].
  DropdownMenuButton.choice({
    super.key,
    required Iterable<T> values,
    required T selected,
    required String Function(T value) labelOf,
    required this.onSelected,
    this.tooltip,
  }) : initialValue = selected,
       itemBuilder = ((_) => [
         for (final value in values)
           IconMenuItem(
             value: value,
             icon: markOf(isPicked: value == selected),
             label: labelOf(value),
           ),
       ]),
       label = Text(labelOf(selected), style: labelStyle);

  /// The entry highlighted when the menu opens, such as the current one.
  final T? initialValue;

  /// Builds the entries each time the menu opens.
  final PopupMenuItemBuilder<T> itemBuilder;

  /// The current value, such as a project or file name; shortened when
  /// space runs out.
  final Widget label;

  /// The style of a current value named in text, in every menu alike.
  static const TextStyle labelStyle = AppTextStyle.body;

  /// Called with the picked entry's value.
  final PopupMenuItemSelected<T> onSelected;

  /// Hover text; the platform's "Show menu" when null.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      initialValue: initialValue,
      tooltip: tooltip,
      position: PopupMenuPosition.under,
      itemBuilder: itemBuilder,
      onSelected: onSelected,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tiny,
        children: [
          Flexible(child: label),
          Icon(
            Icons.arrow_drop_down,
            size: AppIconSize.medium,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  /// The glyph of an entry: the check mark when it is the one
  /// [isPicked], none for the others.
  static IconData? markOf({required bool isPicked}) =>
      isPicked ? Icons.check : null;
}
