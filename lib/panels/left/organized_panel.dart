import 'package:fide/constants/constants.dart';
import 'package:fide/models/asset_kind.dart';
import 'package:fide/models/class_split_result.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_categories.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/left/shared_panel_utils.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/project_categories_provider.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/file_tree_row.dart';
import 'package:fide/widgets/asset_kind_icon.dart';
import 'package:fide/widgets/blocking_task_dialog.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/folder_node.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Organized tab: the project's files grouped by what they are
/// (views, models, services, assets...), flagging files with more than
/// one public class.
class OrganizedPanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const OrganizedPanel({super.key});

  @override
  ConsumerState<OrganizedPanel> createState() => _OrganizedPanelState();
}

class _OrganizedPanelState extends ConsumerState<OrganizedPanel>
    with ProjectTreePanelState<OrganizedPanel> {
  /// The grouping of the tree shown, as of the last build; null while it
  /// is computed.
  ProjectCategories? _categories;

  /// The file last revealed through [organizedRevealPathProvider],
  /// highlighted until another file is selected.
  String? _revealedPath;

  /// Marks the row of [_revealedPath], to scroll it into view.
  final GlobalKey _revealedKey = GlobalKey();

  /// Where a revealed row is scrolled to: the middle of the panel.
  static const double _revealAlignment = 0.5;

  @override
  Widget build(BuildContext context) {
    ref.listen(selectedFileProvider, (previous, next) {
      if (previous?.path != next?.path && _revealedPath != null) {
        setState(() => _revealedPath = null);
      }
    });
    // A file to reveal, asked for while this tab was hidden or just now
    if (ref.watch(organizedRevealPathProvider) case final path?) {
      WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
        if (mounted && ref.read(organizedRevealPathProvider) == path) {
          _reveal(path);
        }
      });
    }
    return buildPanelContent();
  }

  /// Opens the section, group and folders holding the file at [path],
  /// then highlights its row and scrolls to it; says so when the file is
  /// in no group.
  void _reveal(String path) {
    // Kept until the files are grouped, which builds the tab again
    if (_categories == null) return;
    ref.read(organizedRevealPathProvider.notifier).state = null;
    final keys = _expansionKeysTo(path);
    if (keys == null) {
      MessageBox.showInfo(context, 'The Organized tab doesn\'t list this file');
      return;
    }
    setState(() {
      for (final key in keys) {
        expandedState[key] = true;
      }
      _revealedPath = path;
    });
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      final row = _revealedKey.currentContext;
      if (mounted && row != null) {
        Scrollable.ensureVisible(
          row,
          alignment: _revealAlignment,
          duration: AppDuration.editorScroll,
        );
      }
    });
  }

  /// The expansion keys of the section, group and folders holding the
  /// file at [path], outermost first; null when no group lists it.
  List<String>? _expansionKeysTo(String path) {
    final categories = _categories;
    if (categories == null) return null;
    for (final MapEntry(key: category, value: nodes)
        in categories.nodes.entries) {
      if (_foldersTo(path, nodes) case final folders?) {
        return ['category_${category.name}', ...folders];
      }
    }
    for (final MapEntry(key: kind, value: files) in categories.assets.entries) {
      if (_foldersTo(path, files) case final folders?) {
        return ['category_assets', 'assets_${kind.name}', ...folders];
      }
    }
    return null;
  }

  /// The paths of the folders among [nodes] holding the file at [path],
  /// outermost first: empty when [nodes] lists it, null when none holds
  /// it.
  static List<String>? _foldersTo(String path, List<ProjectNode> nodes) {
    for (final node in nodes) {
      if (node.path == path) return const [];
      if (node.isDirectory) {
        if (_foldersTo(path, node.children) case final inner?) {
          return [node.path, ...inner];
        }
      }
    }
    return null;
  }

  /// One section per non-empty category, or a spinner while grouping.
  @override
  Widget buildProjectTree(ProjectNode root) {
    final categories = _categories = ref
        .watch(projectCategoriesProvider(root))
        .value;
    if (categories == null) {
      return const LoadingIndicator();
    }

    final sections = [
      for (final MapEntry(key: category, value: nodes)
          in categories.nodes.entries)
        if (nodes.isNotEmpty)
          _buildCategorySection(
            category,
            nodes,
            categories.sourceFileCounts[category] ?? 0,
            categories.elementCounts[category] ?? 0,
            categories.publicClassCounts[category] ?? 0,
          ),
      if (categories.assets.isNotEmpty || _hasAppIcons)
        _buildAssetsSection(categories.assets),
    ];

    final content = PanelScrollView(children: sections);

    return LayoutBuilder(
      builder: (_, constraints) {
        final isConstrained = constraints.maxHeight.isFinite;

        if (isConstrained) {
          return content;
        }

        // For unconstrained layouts, use a Container with fixed height (no flex)
        return SizedBox(height: AppSize.panelFallbackHeight, child: content);
      },
    );
  }

  /// Handles `_buildCategorySection`.
  Widget _buildCategorySection(
    CodeCategory category,
    List<ProjectNode> nodes,
    int sourceFileCount,
    int elementCount,
    int publicClassCount,
  ) {
    final expansionKey = 'category_${category.name}';
    final isExpanded = expandedState[expansionKey] ?? false;

    // Flutter's rule is one public class per file (private helpers may share
    // it): show the Dart file count, as a warning, only when they differ
    final rightWidget =
        sourceFileCount == 0 || sourceFileCount == publicClassCount
        ? null
        : ContainerCounter.warning(
            icon: Icons.description,
            count: sourceFileCount,
            tooltip:
                '$sourceFileCount files define $publicClassCount public '
                'classes; expected one public class per file',
          );

    return SectionPanel(
      title: category.label,
      isExpanded: isExpanded,
      rightWidget: rightWidget,
      count: elementCount,
      // Built only while the section is open
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final node in nodes) _buildNode(node, category)],
      ),
      onExpansionChanged: (expanded) => expandedState[expansionKey] = expanded,
    );
  }

  /// The Assets section: one group per kind of asset in [assets].
  Widget _buildAssetsSection(Map<AssetKind, List<ProjectNode>> assets) {
    const expansionKey = 'category_assets';
    final isExpanded = expandedState[expansionKey] ?? false;
    return SectionPanel(
      title: 'Assets',
      isExpanded: isExpanded,
      count: assets.values.fold<int>(0, (sum, files) => sum + files.length),
      // Built only while the section is open
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_hasAppIcons) _buildAppIconsRow(),
          for (final MapEntry(key: kind, value: files) in assets.entries)
            _buildAssetGroup(kind, files),
        ],
      ),
      onExpansionChanged: (expanded) => expandedState[expansionKey] = expanded,
    );
  }

  /// Whether the project has platforms with app icons or icon problems.
  bool get _hasAppIcons =>
      ref.watch(appIconReviewProvider).value?.hasIcons ?? false;

  /// The row opening the App Icons view, flagging the icons' problems.
  Widget _buildAppIconsRow() {
    // The row watches what it shows itself: it builds inside its section,
    // after the panel
    return Consumer(
      builder: (context, ref, _) {
        final isVisible = ref.watch(centerViewProvider) == CenterView.appIcons;
        final issueCount =
            ref.watch(appIconReviewProvider).value?.issues.length ?? 0;
        return TreeRow(
          icon: Icon(
            Icons.apps,
            color: Theme.of(context).colorScheme.primary,
            size: AppIconSize.medium,
          ),
          name: 'App Icons',
          highlighted: isVisible,
          onTap: () => showCenterView(ref, CenterView.appIcons),
          trailing: [
            if (issueCount > 0)
              ContainerCounter.warning(
                icon: Icons.apps,
                count: issueCount,
                tooltip:
                    '${issueCount.count('app icon problem')}; click to fix',
              ),
          ],
        );
      },
    );
  }

  /// The [kind] group row and, when expanded, its [files].
  Widget _buildAssetGroup(AssetKind kind, List<ProjectNode> files) {
    final expansionKey = 'assets_${kind.name}';
    final isExpanded = expandedState[expansionKey] ?? false;
    final color = Theme.of(context).colorScheme.primary;
    return TreeBranch(
      header: TreeRow(
        icon: Icon(kind.icon, color: color, size: AppIconSize.medium),
        name: kind.label,
        nameStyle: AppTextStyle.body.copyWith(color: isExpanded ? color : null),
        onTap: () => setState(() => expandedState[expansionKey] = !isExpanded),
        trailing: [
          ContainerCounter(
            count: files.length,
            tooltip: '${kind.label} in the project assets',
          ),
        ],
      ),
      isExpanded: isExpanded,
      children: [for (final file in files) _buildNode(file)],
    );
  }

  /// The row for [node] (and its expanded children) in [category], if any.
  Widget _buildNode(ProjectNode node, [CodeCategory? category]) {
    final isExpanded = expandedState[node.path] ?? false;
    final hasDialogs =
        category == CodeCategory.views &&
        (_categories?.viewsWithDialogs.contains(node.path) ?? false);
    final item = FileSystemItem.fromNode(
      node,
      warning: hasDialogs
          ? 'This file contains a showDialog, we suggest to move dialog related code to single file with dialog logic.'
          : null,
    );

    if (node.isDirectory) {
      final multiClassFileCount = _categories?.multiClassFolders[node.path];
      return FolderNode(
        node: node,
        isExpanded: isExpanded,
        rootPath: projectRoot!.path,
        trailing: multiClassFileCount == null
            ? null
            : ContainerCounter.warning(
                icon: Icons.description,
                count: multiClassFileCount,
                tooltip:
                    '$multiClassFileCount files in this folder define more '
                    'than one public class; expected one public class '
                    'per file',
              ),
        onTap: () => toggleOrOpenNode(node, isExpanded),
        onShowContextMenu: (position) => showNodeContextMenu(node, position),
        children: [
          if (isExpanded)
            for (final child in node.children) _buildNode(child, category),
        ],
      );
    } else {
      final classCount = _categories?.multiClassFiles[node.path];
      final isRevealed = node.path == _revealedPath;
      return FileTreeRow(
        key: isRevealed ? _revealedKey : null,
        isRevealed: isRevealed,
        fileItem: item,
        rootPath: projectRoot!.path,
        onTap: () => handleFileTap(node),
        onContextMenu: (position) => showNodeContextMenu(node, position),
        trailing: classCount == null
            ? null
            : ContainerCounter.warning(
                icon: Icons.data_object,
                count: classCount,
                tooltip:
                    'Defines $classCount public classes; expected one per '
                    'file, a widget\'s State private beside it.\n'
                    'Click to split them.',
                onTap: () => _splitClasses(node, classCount),
              ),
      );
    }
  }

  /// Once confirmed in the blocking dialog, saves the open files, makes each widget's public
  /// State in [node] private and moves every other public class but one
  /// into its own file, updating imports across the project, with the app
  /// blocked meanwhile.
  Future<void> _splitClasses(ProjectNode node, int classCount) async {
    try {
      ClassSplitResult? split;
      var declined = false;
      // The part files the split empties, filled in once it is planned:
      // they go, their tabs showing the file that took in what they held
      final merged = <String, String>{};
      await BlockingTaskDialog.run(
        context,
        title: 'Split ${node.name}',
        step: 'Planning the split of ${node.name}…',
        run: (task) async {
          // Confirmed in the blocking dialog, which then shows the steps
          final confirmed = await task.confirm(
            'Split ${node.name}? It declares $classCount public classes: '
            'each widget\'s State becomes private, every other public '
            'class but one moves into its own file, and imports are '
            'updated across the project.',
            confirmLabel: 'Split',
          );
          if (!confirmed) {
            declined = true;
            return;
          }
          await ref.read(openDocumentsProvider.notifier).applyMoves(
            merged,
            () async {
              final result = await ref
                  .read(classSplitServiceProvider)
                  .plan(projectPath: projectRoot!.path, filePath: node.path);
              // Cancelled while planning: nothing is written
              if (task.isCancelled) return const {};
              split = result;
              merged.addAll(result.mergedFiles);
              return result.files;
            },
          );
        },
      );
      if (!mounted || declined) return;
      if (split case final split?) {
        MessageBox.showSuccess(context, split.summary);
      } else {
        MessageBox.show(context, 'Split cancelled', StatusTone.info);
      }
    } catch (e) {
      if (mounted) MessageBox.showError(context, 'Split failed: $e');
    }
  }
}
