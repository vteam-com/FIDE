import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/header_actions.dart';
import 'package:fide/widgets/hover_fill.dart';
import 'package:fide/widgets/more_menu_button.dart';
import 'package:fide/widgets/optional_tooltip.dart';
import 'package:fide/widgets/path_text.dart';
import 'package:fide/widgets/priority_row.dart';
import 'package:fide/widgets/row_outset.dart';
import 'package:fide/widgets/tree_depth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// One row of a tree or list (files, folders, outline symbols, search
/// results, findings): [icon], [name] with its path as a tooltip, then
/// [trailing] indicators and the row's [actions]. The row fills
/// ([HoverFill]) while the pointer is over it, actions included, so the
/// user sees which entry a button at the far end acts on. In a padded box
/// its glyph lines up with the text beside it, its fill reaching into the
/// box's inset ([RowOutset]).
class TreeRow extends StatelessWidget {
  /// Creates the row for [name].
  const TreeRow({
    super.key,
    required this.icon,
    required this.name,
    this.path,
    this.movedFrom,
    this.depth = 0,
    this.rootPath,
    this.note,
    this.detail,
    this.nameStyle,
    this.highlighted = false,
    this.match,
    this.showMenuButton = false,
    this.showPath = false,
    this.trailing = const [],
    this.actions = const [],
    this.onTap,
    this.onContextMenu,
    this.wraps = false,
  });

  /// The row of the file at [path], with its icon, shown as its path
  /// relative to [rootPath]: folders dimmed and the file name bold, as
  /// [PathText] shows every path; its menu button opens [onContextMenu]
  /// when given, such as the actions of a path on disk.
  TreeRow.filePath(
    String path, {
    Key? key,
    String? rootPath,
    bool highlighted = false,
    VoidCallback? onTap,
    ValueChanged<Offset>? onContextMenu,
  }) : this(
         key: key,
         icon: FileIconUtils.ofPath(path),
         name: p.basename(path),
         path: path,
         rootPath: rootPath,
         highlighted: highlighted,
         showPath: true,
         onTap: onTap,
         showMenuButton: onContextMenu != null,
         onContextMenu: onContextMenu,
       );

  /// Buttons acting on the entry, at the row's end: kept within reach
  /// when the row narrows, [trailing] hiding and the name ellipsizing
  /// first.
  final List<Widget> actions;

  /// The glyph of an entry without one, such as a leaf among branches:
  /// as wide as a branch's chevron, so their names line up.
  static const Widget blankIcon = SizedBox.square(
    dimension: AppIconSize.medium,
  );

  /// Nesting level below the row's [TreeDepth]; each level indents the
  /// row's content by one step, inside its fill.
  final int depth;

  /// Facts after [name], dimmed and joined to it by
  /// [AppStrings.factSeparator], such as `-4% (2 warnings)`; none when
  /// null.
  final String? detail;

  /// Whether the row is filled and its name bold, marking the current or
  /// matching entry.
  final bool highlighted;

  /// The entry's glyph.
  final Widget icon;

  /// The part of [name] matching a search, highlighted; none when null.
  final TextRange? match;

  /// Where the entry moved from, as an absolute path: shown after [path]
  /// when the row shows it, and in the tooltip; null when it didn't move.
  final String? movedFrom;

  /// The entry's name.
  final String name;

  /// Style of [name] (color, strike-through…), on top of the row's font.
  final TextStyle? nameStyle;

  /// Extra line shown in the tooltip (under the path, when given), such as
  /// a warning or a date.
  final String? note;

  /// Opens the context menu at the given global position.
  final ValueChanged<Offset>? onContextMenu;

  /// Called when the row is tapped.
  final VoidCallback? onTap;

  /// Full path of the entry, shown as the tooltip; no tooltip when null.
  final String? path;

  /// Project root; the tooltip shows [path] relative to it when given.
  final String? rootPath;

  /// Whether to show the "more" button that opens the context menu.
  final bool showMenuButton;

  /// Whether the row shows [path], relative to [rootPath], instead of
  /// [name].
  final bool showPath;

  /// Indicators after the name, such as counts, badges or status icons.
  final List<Widget> trailing;

  /// Whether [name] wraps onto more lines when the row is too narrow for
  /// it, rather than ending in an ellipsis: for a row whose name is the
  /// whole message, such as a quality issue.
  final bool wraps;
  @override
  Widget build(BuildContext context) {
    final path = this.path;
    final onContextMenu = this.onContextMenu;
    final root = rootPath;
    final shownPath = path == null ? null : PathText.shownPath(path, root);
    final tooltipLines = [?shownPath, ?_movedNote(path), ?note];
    final tooltip = tooltipLines.isEmpty ? null : tooltipLines.join('\n\n');
    final style = (highlighted ? AppTextStyle.bodyStrong : AppTextStyle.body)
        .merge(nameStyle);
    final text = showPath && path != null
        ? PathText(path, rootPath: root, movedFrom: movedFrom, style: style)
        : Text.rich(
            _highlighted(context, match),
            style: style,
            overflow: wraps ? null : TextOverflow.ellipsis,
            maxLines: wraps ? null : 1,
          );
    final buttons = [
      ...actions,
      if (showMenuButton && onContextMenu != null)
        MoreMenuButton(onPressed: onContextMenu),
    ];
    final extras = [...trailing, ...buttons];
    return RowOutset(
      child: HoverFill(
        selected: highlighted,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.transparent,
          // None without a menu, so a row doing nothing takes no focus
          onSecondaryTapDown: onContextMenu == null
              ? null
              : (details) => onContextMenu(details.globalPosition),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSize.rowHeight),
            alignment: AlignmentDirectional.centerStart,
            padding: AppPadding.listItem.add(
              EdgeInsetsDirectional.only(
                start: TreeDepth.indentOf(TreeDepth.of(context) + depth),
              ),
            ),
            // In a narrow panel the name keeps its room; the indicators hide,
            // the buttons staying within reach
            child: PriorityRow(
              spacing: AppSpacing.tiny,
              leading: icon,
              title: OptionalTooltip(message: tooltip, child: text),
              // Buttons alone are built once, as the part that stays
              trailing: trailing.isEmpty ? null : _inRow(extras),
              essentialTrailing: _inRow(buttons),
            ),
          ),
        ),
      ),
    );
  }

  /// [detail] after the name, dimmed; null without one.
  TextSpan? _detailSpan(BuildContext context) {
    final detail = this.detail;
    return detail == null
        ? null
        : TextSpan(
            text: '${AppStrings.factSeparator}$detail',
            style: AppTextStyle.secondary(context),
          );
  }

  /// [name] with the part in [match] highlighted as a search match.
  TextSpan _highlighted(BuildContext context, TextRange? match) {
    final name = this.name;
    if (match == null || !match.isValid || match.end > name.length) {
      return TextSpan(
        children: [
          TextSpan(text: name),
          ?_detailSpan(context),
        ],
      );
    }
    return TextSpan(
      children: [
        TextSpan(text: match.textBefore(name)),
        TextSpan(
          text: match.textInside(name),
          style: AppTextStyle.match(context),
        ),
        TextSpan(text: match.textAfter(name)),
        ?_detailSpan(context),
      ],
    );
  }

  /// [children] side by side, null when there are none.
  static Widget? _inRow(List<Widget> children) =>
      children.isEmpty ? null : HeaderActions(children: children);

  /// Where the entry at [path] moved from, said for the tooltip: renamed
  /// in its folder, or moved from another; null when it didn't move.
  String? _movedNote(String? path) {
    final movedFrom = this.movedFrom;
    if (movedFrom == null) return null;
    final verb = path != null && p.dirname(path) == p.dirname(movedFrom)
        ? AppStrings.renamed
        : EditorStrings.moved;
    return EditorStrings.verbFromMovedFrom(
      verb,
      PathText.shownPath(movedFrom, rootPath),
    );
  }
}
