import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/inspector_node.dart';
import 'package:fide/models/inspector_tree.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/widget_inspector_notifier.dart';
import 'package:fide/widgets/clickable.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/expansion_chevron.dart';
import 'package:fide/widgets/filter_field.dart';
import 'package:fide/widgets/lazy_row_reveal.dart';
import 'package:fide/widgets/optional_tooltip.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_list_view.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The widgets of [platform]'s app debugged that the project's code
/// creates, as a lazy tree: each row the widget's class, the text it
/// draws, and the most serious quality issue found on the line creating
/// it; a tap picks it (marked in the app, its line shown in the editor),
/// its chevron opens or closes it. The widget picked in the app or by the
/// editor's caret is scrolled into view; the filter keeps the widgets
/// whose class or text matches, with those holding them.
class WidgetTreeView extends ConsumerStatefulWidget {
  /// Creates the tree of [platform]'s app.
  const WidgetTreeView({super.key, required this.platform});

  /// The platform whose app is inspected.
  final FlutterPlatform platform;

  @override
  ConsumerState<WidgetTreeView> createState() => _WidgetTreeViewState();
}

class _WidgetTreeViewState extends ConsumerState<WidgetTreeView> {
  final TextEditingController _filter = TextEditingController();

  final ScrollController _scroll = ScrollController();

  /// Marks the picked widget's row, to scroll it into view.
  final GlobalKey _pickedKey = GlobalKey();

  /// The rows shown, as last built.
  List<TreeListRow<InspectorNode>> _rows = const [];

  @override
  void dispose() {
    _filter.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _filter.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final provider = widgetInspectorProvider(widget.platform);
    ref.listen(
      provider.select((inspector) => inspector.selectedId),
      (_, picked) => _reveal(picked),
    );
    final inspector = ref.watch(provider);
    final tree = inspector.tree;
    if (tree == null) {
      return EmptyLabel(
        inspector.isLoading
            ? AppStrings.inspectorReading
            : AppStrings.inspectorNoWidgets,
      );
    }
    final query = _filter.text.trim().toLowerCase();
    final kept = query.isEmpty ? null : _keptIds(tree, query);
    bool isOpen(InspectorNode node) =>
        kept != null || !inspector.collapsed.contains(node.id);
    Iterable<InspectorNode> shown(Iterable<InspectorNode> nodes) =>
        kept == null ? nodes : nodes.where((node) => kept.contains(node.id));
    final rows = _rows = TreeListView.flatten(
      shown([tree.root]),
      childrenOf: (node) => isOpen(node) ? shown(node.children) : const [],
    );
    return Column(
      children: [
        Expanded(
          child: rows.isEmpty
              ? const EmptyLabel(AppStrings.inspectorNoMatch)
              : TreeListView(
                  rows: rows,
                  controller: _scroll,
                  rowBuilder: (_, node) => _WidgetRow(
                    key: node.id == inspector.selectedId ? _pickedKey : null,
                    node: node,
                    platform: widget.platform,
                    isOpen: isOpen(node),
                    isPicked: node.id == inspector.selectedId,
                  ),
                ),
        ),
        FilterField(controller: _filter),
      ],
    );
  }

  /// The ids of the widgets of [tree] whose class or text holds [query],
  /// and of those holding them.
  static Set<String> _keptIds(InspectorTree tree, String query) => {
    for (final node in tree.root.all)
      if (node.type.toLowerCase().contains(query) ||
          (node.text?.toLowerCase().contains(query) ?? false)) ...[
        node.id,
        ...tree.ancestorsOf(node.id),
      ],
  };

  /// Scrolls the row of the widget [picked] into view.
  void _reveal(String? picked) {
    if (picked == null) return;
    revealLazyRow(
      key: _pickedKey,
      controller: _scroll,
      indexOf: () => _rows.indexWhere((row) => row.node.id == picked),
      rowCount: () => _rows.length,
      isMounted: () => mounted,
      alignment: lazyRowCentered,
    );
  }
}

/// The row of one widget of the tree.
class _WidgetRow extends ConsumerWidget {
  const _WidgetRow({
    super.key,
    required this.node,
    required this.platform,
    required this.isOpen,
    required this.isPicked,
  });

  /// Whether the row is open on the widgets it holds.
  final bool isOpen;

  /// Whether the widget is the one picked.
  final bool isPicked;

  /// The widget shown.
  final InspectorNode node;

  /// The platform whose app is inspected.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inspector = ref.read(widgetInspectorProvider(platform).notifier);
    final location = node.location;
    final issues = location == null
        ? const []
        : ref.watch(
            qualityIssueIndexProvider.select(
              (index) => index.issuesAt(location.path, location.line),
            ),
          );
    final tone = StatusTone.mostSerious(issues.map((issue) => issue.tone));
    final text = node.text;
    return TreeRow(
      icon: node.children.isEmpty
          ? const SizedBox.square(dimension: AppIconSize.medium)
          : Clickable(
              onTap: () => inspector.toggle(node.id),
              child: ExpansionChevron(isExpanded: isOpen),
            ),
      // The text it draws after its class, as `Text "Hello"`, cut short
      // with the name when the row narrows
      name: text == null
          ? node.type
          : AppStrings.widgetWithText(node.type, text),
      nameStyle: AppTextStyle.code,
      highlighted: isPicked,
      // The place creating it, as `lib/a.dart:12`
      path: location?.toString(),
      rootPath: ref.watch(currentProjectPathProvider),
      trailing: [
        if (tone != null)
          OptionalTooltip(
            message: issues.map((issue) => issue.label).join('\n'),
            child: StatusIndicator.tone(tone),
          ),
      ],
      onTap: () => inspector.pick(node.id),
    );
  }
}
