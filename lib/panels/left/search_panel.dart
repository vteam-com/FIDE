import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/project_search_state.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/search_result_node.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/project_search_controller.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/search_result_row.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/blocking_task_dialog.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/foldername_widget.dart' show FolderNameWidget;
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/search_replace_field.dart';
import 'package:fide/widgets/search_toggle_icons.dart';
import 'package:fide/widgets/tree_list_view.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Search tab: finds text or references across the project at
/// [projectPath] and opens the matches in the editor.
class SearchPanel extends ConsumerStatefulWidget {
  /// The project searched.
  final String projectPath;

  /// Creates the panel for the project at [projectPath].
  const SearchPanel({super.key, required this.projectPath});

  @override
  ConsumerState<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends ConsumerState<SearchPanel> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// Replacement text for every match in the results.
  final TextEditingController _replaceController = TextEditingController();

  final Map<String, bool> _expandedState = {};

  /// The search, kept while the tab is closed.
  ProjectSearchController get _search =>
      ref.read(projectSearchControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    // The results kept while the tab was closed, under what they matched
    _searchController.text = ref.read(projectSearchControllerProvider).query;
    // Searches requested before this tab was built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final query = ref.read(projectSearchRequestProvider);
      if (query != null) _startSearch(query);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _replaceController.dispose();
    super.dispose();
  }

  /// Focuses the input with its text selected, first searching for [query]
  /// unless it is empty.
  void _startSearch(String query) {
    ref.read(projectSearchRequestProvider.notifier).state = null;
    if (query.isNotEmpty) {
      _searchController.text = query;
      _performSearch();
    }
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
    _searchFocusNode.requestFocus();
  }

  /// Searches the project's source folders for the query typed.
  Future<void> _performSearch() =>
      _search.search(widget.projectPath, _searchController.text);

  /// Sets the search's options, then searches again for the query typed,
  /// if any.
  void _setOptions({bool? matchCase, bool? wholeWord}) {
    _search.setOptions(matchCase: matchCase, wholeWord: wholeWord);
    if (_searchController.text.isNotEmpty) _performSearch();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(projectSearchRequestProvider, (_, next) {
      if (next != null) _startSearch(next);
    });
    // The project and its source folders open on new results, showing
    // their matches
    ref.listen(projectSearchControllerProvider.select((state) => state.tree), (
      _,
      tree,
    ) {
      if (tree == null) return;
      final paths = ProjectPaths(widget.projectPath);
      setState(() {
        _expandedState
          ..[paths.root] = true
          ..addAll({for (final dir in paths.sourceDirs) dir: true});
      });
    });
    final search = ref.watch(projectSearchControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HeaderBar(
          child: SearchReplaceField(
            searchField: AppTextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              hintText: 'Search in lib/',
              icon: Icons.search,
              clearable: true,
              onCleared: _search.clear,
              onSubmitted: (_) => _performSearch(),
            ),
            searchActions: [
              SearchToggleIcons(
                caseSensitive: search.matchCase,
                wholeWord: search.wholeWord,
                showWholeWord: true,
                onCaseSensitiveChanged: (value) =>
                    _setOptions(matchCase: value),
                onWholeWordChanged: (value) => _setOptions(wholeWord: value),
              ),
            ],
            replaceController: _replaceController,
            onReplaceAll: search.tree == null
                ? null
                : () => _replaceAll(search),
          ),
        ),

        // Results
        Expanded(
          child: switch (search.tree) {
            final tree? => _buildResults(tree, search.unlistedCount),
            null when search.isSearching => const LoadingIndicator(),
            null => _buildEmpty(search),
          },
        ),
      ],
    );
  }

  /// What the panel shows without results of [search]: how to search
  /// before any search, why the last one failed with a way to run it
  /// again, or that it found nothing, naming the toggles that may have
  /// narrowed it.
  Widget _buildEmpty(ProjectSearchState search) {
    if (search.error case final error?) {
      return EmptyState.error(
        title: 'Search Failed',
        message: ReadableError.describe(error),
        child: RefreshButton(onPressed: _performSearch),
      );
    }
    if (search.query.isEmpty) {
      return const EmptyState(
        icon: Icons.search,
        message: 'Type text and press Return to search lib/',
      );
    }
    final narrowing = [
      if (search.matchCase) 'Match Case',
      if (search.wholeWord) 'Whole Word',
    ];
    return EmptyState(
      icon: Icons.search_off,
      message: [
        'No results for "${search.query}"',
        if (narrowing.isNotEmpty)
          '${narrowing.join(' and ')} narrowed the search',
      ].join('\n'),
    );
  }

  /// Replaces every match of [search], once confirmed in the blocking
  /// dialog, the app blocked meanwhile, then searches again.
  Future<void> _replaceAll(ProjectSearchState search) async {
    final replacement = _replaceController.text;
    final outcome = await BlockingTaskDialog.run<ActionOutcome?>(
      context,
      title: 'Replace All',
      step: 'Replacing every "${search.query}"…',
      run: (task) async {
        final confirmed = await task.confirm(
          'Replace every "${search.query}" with "$replacement" in '
          '${search.matchingFiles.length.count('file')}?',
          confirmLabel: 'Replace',
        );
        if (!confirmed) return null;
        return _search.replaceAll(widget.projectPath, replacement, task: task);
      },
    );
    if (outcome == null || !mounted) return;
    MessageBox.showOutcome(context, outcome);
    _searchController.text = search.query;
  }

  /// The results [tree], built a screenful at a time: its folders, its
  /// files each over its matches, then how many matches, [unlistedCount],
  /// are not listed.
  Widget _buildResults(SearchResultNode tree, int unlistedCount) {
    final rows = TreeListView.flatten<Object>(
      [
        ...tree.children,
        // The count of unlisted matches is the last row
        if (unlistedCount > 0) unlistedCount,
      ],
      childrenOf: (node) => switch (node) {
        // A file always shows its matches
        SearchResultNode(isDirectory: false, :final matches) => matches,
        final SearchResultNode folder when _isExpanded(folder) =>
          folder.children,
        _ => const [],
      },
    );
    return TreeListView<Object>(
      rows: rows,
      rowBuilder: (_, node) => switch (node) {
        final SearchResultNode folder when folder.isDirectory =>
          _buildDirectoryResultNode(folder),
        final SearchResultNode file => _buildFileResultNode(file),
        final SearchResult match => SearchResultRow(
          result: match,
          rootPath: widget.projectPath,
        ),
        _ => _buildUnlistedCount(unlistedCount),
      },
    );
  }

  /// Whether the results folder [node] is open.
  bool _isExpanded(SearchResultNode node) => _expandedState[node.path] ?? false;

  /// The folder [node] of the results, expanding to its results.
  Widget _buildDirectoryResultNode(SearchResultNode node) {
    final isExpanded = _isExpanded(node);
    return FolderNameWidget(
      node: node.folderNode,
      isExpanded: isExpanded,
      onTap: () => setState(() => _expandedState[node.path] = !isExpanded),
    );
  }

  /// The file [node] of the results, opening the file; its matches follow
  /// in rows of their own.
  Widget _buildFileResultNode(SearchResultNode node) {
    return TreeRow.filePath(
      node.path,
      rootPath: widget.projectPath,
      onTap: () => openFile(ref.read, node.path),
    );
  }

  /// The line telling how many matches past the limit, [unlistedCount],
  /// are not listed.
  Widget _buildUnlistedCount(int unlistedCount) {
    return Padding(
      padding: AppPadding.listItem,
      child: EmptyLabel(
        '${unlistedCount.localized} more not listed; '
        'narrow the search to see them',
      ),
    );
  }
}
