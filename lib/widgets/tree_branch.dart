import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/expansion_chevron.dart';
import 'package:fide/widgets/tree_depth.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:material_ui/material_ui.dart';

/// A tree entry that holds others, such as a folder: its [header] row and,
/// when expanded, its [children] one [TreeDepth] deeper, each row
/// indenting its content inside its fill (other content through
/// `TreeIndent`), or an empty-folder label when it [isEmpty].
class TreeBranch extends StatelessWidget {
  /// Creates a branch under [header].
  const TreeBranch({
    super.key,
    required this.header,
    required this.isExpanded,
    required this.children,
    this.isEmpty = false,
  });

  /// A branch named [name], in code style when [isCode], such as a
  /// finding's value or a file's path, else as text, such as a group's
  /// title, or in [nameStyle] when given, its row filled while open or [highlighted], that [onToggle]
  /// opens and closes, its chevron then its [icon] when given, with the
  /// [count] of its entries, the [trailing] indicators and the [actions]
  /// acting on it; [children] builds its entries only while it is open,
  /// so a closed branch of many places costs nothing.
  TreeBranch.toggled({
    Key? key,
    required String name,
    required bool isExpanded,
    required VoidCallback onToggle,
    required List<Widget> Function() children,
    Widget? icon,
    int? count,
    List<Widget> trailing = const [],
    List<Widget> actions = const [],
    bool isCode = true,
    TextStyle? nameStyle,
    bool highlighted = false,
  }) : this(
         key: key,
         header: TreeRow(
           icon: icon == null
               ? ExpansionChevron(isExpanded: isExpanded)
               : Row(
                   mainAxisSize: MainAxisSize.min,
                   spacing: AppSpacing.tiny,
                   children: [
                     ExpansionChevron(isExpanded: isExpanded),
                     icon,
                   ],
                 ),
           name: name,
           nameStyle: nameStyle ?? (isCode ? AppTextStyle.code : null),
           highlighted: highlighted || isExpanded,
           trailing: [
             if (count != null) ContainerCounter(count: count),
             ...trailing,
           ],
           actions: actions,
           onTap: onToggle,
         ),
         isExpanded: isExpanded,
         children: isExpanded ? children() : const [],
       );

  /// Entries shown under the header when expanded.
  final List<Widget> children;

  /// The branch's own row.
  final Widget header;

  /// Whether the branch holds no entries at all; a filter can hide every
  /// one of [children] of a branch that is not empty.
  final bool isEmpty;

  /// Whether the branch is open.
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    final depth = TreeDepth.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        header,
        if (isExpanded)
          TreeDepth(
            depth: depth + 1,
            child: isEmpty
                ? const EmptyLabel(EditorStrings.emptyFolder)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children,
                  ),
          ),
      ],
    );
  }
}
