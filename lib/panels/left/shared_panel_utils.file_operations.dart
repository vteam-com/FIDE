part of 'shared_panel_utils.dart';

/// The tree panels' create, rename, move and delete flows: asks the user through
/// dialogs, does the work through [FileEntryService], renaming as
/// [renameInProject] does, refreshes the tree and reports the outcome.
class FileOperations {
  final FileEntryService _files;

  /// Renames an entry of the project, pointing every directive naming a
  /// Dart file it renames at its new path, returning the files it
  /// rewrote: [renameInProject].
  final Future<Map<String, String>> Function(
    String from,
    String to, {
    required bool isDirectory,
  })
  _rename;

  /// Creates the flows on top of [_files], renaming with [_rename].
  const FileOperations(this._files, this._rename);

  /// Asks for a name and creates a file in the [parent] folder.
  Future<void> createNewFile(
    BuildContext context,
    ProjectNode parent,
    VoidCallback onRefresh,
  ) => _createEntry(context, parent, onRefresh, isDirectory: false);

  /// Asks for a name and creates a folder in the [parent] folder.
  Future<void> createNewFolder(
    BuildContext context,
    ProjectNode parent,
    VoidCallback onRefresh,
  ) => _createEntry(context, parent, onRefresh, isDirectory: true);

  /// Confirms, then deletes [node] (a folder with all its contents).
  Future<void> deleteFile(
    BuildContext context,
    ProjectNode node,
    VoidCallback onRefresh,
  ) async {
    final confirmed = await MessageBox.confirm(
      context,
      title: EditorStrings.delete,
      message: EditorStrings.areYouSureYouWantTo(node.name),
      confirmLabel: EditorStrings.delete,
    );

    if (!context.mounted || !confirmed) return;

    await _run(
      context,
      onRefresh,
      () => _files.delete(node.path, isDirectory: node.isDirectory),
      successMessage: EditorStrings.deletedNodeName(node.name),
      failedAction: EditorStrings.deleteVerb,
    );
  }

  /// Asks for a new name and renames [node] in place, every directive
  /// naming a Dart file it renames following it, as every Rename asks
  /// and reports ([RenamePrompt]).
  Future<void> renameFile(
    BuildContext context,
    ProjectNode node,
    VoidCallback onRefresh,
  ) => RenamePrompt.show(
    context,
    name: node.name,
    rename: (newName) async {
      final newPath = p.join(p.dirname(node.path), newName);
      if (_files.exists(newPath)) {
        throw StateError(EditorStrings.aFileOrFolderWith);
      }
      final files = await _rename(
        node.path,
        newPath,
        isDirectory: node.isDirectory,
      );
      onRefresh();
      return files;
    },
  );

  /// Moves [node] into [folder], in the project at [projectPath], every
  /// directive naming a Dart file it moves following it, as Rename does;
  /// the app is blocked meanwhile, the move confirmed first in its dialog,
  /// as a drop can be a slip, then how it went shown there.
  Future<void> move(
    BuildContext context,
    ProjectNode node,
    String folder,
    VoidCallback onRefresh, {
    required String projectPath,
  }) async {
    final paths = ProjectPaths(projectPath);
    final into = p.equals(folder, projectPath)
        ? EditorStrings.theProjectFolder
        : paths.relativeOf(folder);
    final to = p.join(folder, node.name);
    await BlockingTaskDialog.runToOutcome(
      context,
      title: '${AppStrings.move} ${node.name}',
      step: EditorStrings.movingInto(node.name, into),
      run: (task) async {
        final confirmed = await task.confirm(
          EditorStrings.moveConfirmation(paths.relativeOf(node.path), into),
          confirmLabel: AppStrings.move,
        );
        if (!confirmed || task.isCancelled) return null;
        return ActionGuard.run(EditorStrings.moveAction(node.name), () async {
          final written = await _rename(
            node.path,
            to,
            isDirectory: node.isDirectory,
          );
          onRefresh();
          final pointed = written.keys
              .where((path) => !p.equals(path, to) && !p.isWithin(to, path))
              .length;
          return ActionOutcome.success(
            EditorStrings.movedInto(
              node.name,
              into,
              pointed == 0 ? null : pointed.count(AppStrings.fileNoun),
            ),
          );
        });
      },
    );
  }

  /// Asks for a name and creates a file or folder in [parent].
  Future<void> _createEntry(
    BuildContext context,
    ProjectNode parent,
    VoidCallback onRefresh, {
    required bool isDirectory,
  }) async {
    if (!parent.isDirectory) return;

    final kind = isDirectory ? AppStrings.folderNoun : AppStrings.fileNoun;
    final result = await MessageBox.promptForText(
      context,
      title: isDirectory ? EditorStrings.newFolder : EditorStrings.newFile,
      labelText: isDirectory
          ? EditorStrings.folderName
          : EditorStrings.fileName,
      hintText: isDirectory
          ? EditorStrings.enterFolderName
          : EditorStrings.enterFileNameEG,
      confirmLabel: AppStrings.create,
    );

    if (!context.mounted || result == null || result.isEmpty) return;

    final targetPath = p.join(parent.path, result);
    if (_files.exists(targetPath)) {
      MessageBox.showError(
        context,
        EditorStrings.aKindWithThisNameAlready(kind),
      );
      return;
    }

    await _run(
      context,
      onRefresh,
      () => _files.create(targetPath, isDirectory: isDirectory),
      successMessage: EditorStrings.createdKindResult(kind, result),
      failedAction: EditorStrings.createTheKind(kind),
    );
  }

  /// Runs [operation], refreshes the tree and reports success or failure.
  Future<void> _run(
    BuildContext context,
    VoidCallback onRefresh,
    Future<void> Function() operation, {
    required String successMessage,
    required String failedAction,
  }) async {
    try {
      await operation();
      onRefresh();
      if (context.mounted) MessageBox.showSuccess(context, successMessage);
    } catch (e) {
      if (context.mounted) {
        MessageBox.showError(context, ReadableError.failed(failedAction, e));
      }
    }
  }
}
