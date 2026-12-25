part of 'shared_panel_utils.dart';

/// Behaviour shared by the project tree panels (Folder and Organized):
/// the tree's expansion state, following the loaded project, file taps,
/// context menus and refresh. The panel's `build` returns
/// [buildPanelContent], which shows [buildProjectTree] once a project is
/// loaded.
mixin ProjectTreePanelState<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  /// Expanded/collapsed state by directory path, or by section key.
  final Map<String, bool> expandedState = {};

  /// Root of the tree the panel is showing, if a project is loaded.
  ProjectNode? projectRoot;

  /// Create, rename, move and delete flows for the context menu and drops.
  late final FileOperations _fileOperations = FileOperations(
    ref.read(fileEntryServiceProvider),
    (from, to, {required isDirectory}) =>
        renameInProject(ref.read, from, to, isDirectory: isDirectory),
  );

  /// Follows the loaded project, rebuilding when its tree changes in
  /// place (file system events), and shows [buildProjectTree] once
  /// there is one, the placeholder until then. Call it from `build`.
  Widget buildPanelContent() {
    final root = ref.watch(currentProjectRootProvider);
    final isProjectLoaded = ref.watch(projectLoadedProvider);
    ref.watch(projectTreeRevisionProvider);
    syncProjectRoot(root);
    return !isProjectLoaded || root == null
        ? const NoProjectPlaceholder()
        : buildProjectTree(root);
  }

  /// The panel's tree of [root], the loaded project.
  Widget buildProjectTree(ProjectNode root);

  /// The file last revealed, highlighted until another file is selected.
  String? revealedPath;

  /// Marks the row of [revealedPath], to scroll it into view.
  final GlobalKey revealedKey = GlobalKey();

  /// Reveals, through [reveal], the file [request] asks for, asked while
  /// the tab was hidden or just now, once the frame is built, and drops
  /// the highlight of [revealedPath] when another file is selected. Call
  /// it from `build`.
  void followRevealRequests(
    SettableProvider<String?> request,
    void Function(String path) reveal,
  ) {
    ref.listen<FileSystemItem?>(selectedFileProvider, (previous, next) {
      if (previous?.path != next?.path && revealedPath != null) {
        setState(() => revealedPath = null);
      }
    });
    if (ref.watch(request) case final path?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Several builds may schedule it; the first one handles it
        if (mounted && ref.read(request) == path) reveal(path);
      });
    }
  }

  /// Loads [node]'s children if it is a directory that hasn't been loaded.
  Future<LoadChildrenResult> ensureDirectoryLoaded(ProjectNode node) async {
    if (!node.isDirectory || node.children.isNotEmpty) {
      return LoadChildrenResult.success;
    }
    return ref.read(projectTreeReaderProvider).loadChildren(node);
  }

  /// Opens [node] as the selected file, with the Git status its row shows;
  /// the selected file, clicked again, folds or unfolds its outline
  /// instead.
  void handleFileTap(ProjectNode node) {
    if (ref.read(selectedFileProvider)?.path == node.path) {
      final folded = ref.read(foldedOutlinePathProvider.notifier);
      folded.set(
        ref.read(foldedOutlinePathProvider) == node.path ? null : node.path,
      );
      return;
    }

    final root = projectRoot;
    // The status the Git badge already loaded; no Git process per tap
    final gitStatus = root == null
        ? GitFileStatus.clean
        : ref.read(
            gitFileStatusProvider((projectPath: root.path, path: node.path)),
          );
    openItem(ref.read, FileSystemItem.fromNode(node, gitStatus: gitStatus));
  }

  /// Called after the tree is replaced or reloaded; panels clear caches
  /// derived from it here.
  void onProjectTreeChanged() {}

  /// Re-enumerates the whole project tree and rebuilds.
  Future<void> refreshProjectTree() async {
    final root = projectRoot;
    if (root == null) return;

    try {
      await ref.read(projectTreeReaderProvider).loadTree(root);
      if (!mounted) return;
      ref.read(projectTreeRevisionProvider.notifier).bump();
      onProjectTreeChanged();
      if (mounted) {
        setState(() {});
      }
    } catch (e) {
      showError(ReadableError.failed(EditorStrings.refreshTheProjectTree, e));
    }
  }

  /// Runs the context-menu [action] chosen for [node].
  void runNodeAction(NodeAction action, ProjectNode node) {
    switch (action) {
      case NodeAction.newFile:
        _fileOperations.createNewFile(context, node, refreshProjectTree);
      case NodeAction.newFolder:
        _fileOperations.createNewFolder(context, node, refreshProjectTree);
      case NodeAction.rename:
        _fileOperations.renameFile(context, node, refreshProjectTree);
      case NodeAction.delete:
        _fileOperations.deleteFile(context, node, refreshProjectTree);
    }
  }

  /// Moves [node], dropped on the tree, into [folder], imports following
  /// a Dart file it moves ([FileOperations.move]).
  void moveNode(ProjectNode node, String folder) {
    final root = projectRoot;
    if (root == null) return;
    _fileOperations.move(
      context,
      node,
      folder,
      refreshProjectTree,
      projectPath: root.path,
    );
  }

  /// Shows an error message with a copy button.
  void showError(String message) {
    MessageBox.showError(context, message);
  }

  /// Shows the file/folder context menu for [node] at [position]: the
  /// [FileAction]s that apply to it, then the [NodeAction]s.
  void showNodeContextMenu(ProjectNode node, Offset position) {
    final projectPath = projectRoot?.path;
    final analyzerFiles = ref.read(analyzerFindingFilesProvider).keys;
    showActionMenu(context, position, [
      for (final action in FileAction.values)
        if (action.inProjectTrees &&
            action.appliesTo(
              node.path,
              isDirectory: node.isDirectory,
              projectPath: projectPath,
              analyzerFiles: analyzerFiles,
            ))
          action.menuItem(
            context,
            ref,
            node.path,
            isDirectory: node.isDirectory,
          ),
      for (final action in NodeAction.values)
        if (action.appliesTo(node))
          IconMenuItem(
            value: () => runNodeAction(action, node),
            icon: action.icon,
            label: action.label,
            isError: action.isDestructive,
          ),
    ]);
  }

  /// Collapses or expands a directory (loading its children on first
  /// expand), or opens a file.
  Future<void> toggleOrOpenNode(ProjectNode node, bool isExpanded) async {
    if (!node.isDirectory) {
      handleFileTap(node);
      return;
    }

    setState(() => expandedState[node.path] = !isExpanded);
    if (isExpanded) return;

    final result = await ensureDirectoryLoaded(node);
    if (!mounted) return;
    switch (result) {
      case LoadChildrenResult.success:
        setState(() {});
      case LoadChildrenResult.accessDenied:
        showError(EditorStrings.accessDeniedNodeName(node.name));
      case LoadChildrenResult.fileSystemError ||
          LoadChildrenResult.unknownError:
        showError(EditorStrings.failedToLoadDirectoryNodeName(node.name));
    }
  }

  /// Adopts [root] when the loaded project changes. Call it from `build`
  /// before reading the tree; it mutates state without `setState` because
  /// the build in progress already uses the new values.
  void syncProjectRoot(ProjectNode? root) {
    if (root == projectRoot) return;
    projectRoot = root;
    expandedState.clear();
    onProjectTreeChanged();
  }
}
