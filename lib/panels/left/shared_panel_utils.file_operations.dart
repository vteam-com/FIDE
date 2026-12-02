part of 'shared_panel_utils.dart';

/// The tree panels' create, rename and delete flows: asks the user through
/// dialogs, does the work through [FileEntryService], renaming as
/// [renameInProject] does, refreshes the tree and reports the outcome.
class FileOperations {
  final FileEntryService _files;

  /// Renames an entry of the project, pointing every directive naming a
  /// Dart file it renames at its new path: [renameInProject].
  final Future<void> Function(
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
      title: AppStrings.delete,
      message:
          'Are you sure you want to delete "${node.name}"? This action cannot be undone.',
      confirmLabel: AppStrings.delete,
    );

    if (!context.mounted || !confirmed) return;

    await _run(
      context,
      onRefresh,
      () => _files.delete(node.path, isDirectory: node.isDirectory),
      successMessage: 'Deleted "${node.name}"',
      failurePrefix: 'Failed to delete',
    );
  }

  /// Asks for a new name and renames [node] in place, every directive
  /// naming a Dart file it renames following it.
  Future<void> renameFile(
    BuildContext context,
    ProjectNode node,
    VoidCallback onRefresh,
  ) async {
    final result = await MessageBox.promptForText(
      context,
      title: AppStrings.rename2,
      labelText: 'New name',
      hintText: 'Enter new ${node.isDirectory ? 'folder' : 'file'} name',
      confirmLabel: AppStrings.rename2,
      initialText: node.name,
    );

    if (!context.mounted ||
        result == null ||
        result.isEmpty ||
        result == node.name) {
      return;
    }

    final newPath = p.join(p.dirname(node.path), result);
    if (_files.exists(newPath)) {
      MessageBox.showError(
        context,
        'A file or folder with this name already exists',
      );
      return;
    }

    await _run(
      context,
      onRefresh,
      () => _rename(node.path, newPath, isDirectory: node.isDirectory),
      successMessage: 'Renamed to "$result"',
      failurePrefix: 'Failed to rename',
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

    final kind = isDirectory ? 'folder' : AppStrings.file2;
    final result = await MessageBox.promptForText(
      context,
      title: isDirectory ? 'New Folder' : 'New File',
      labelText: isDirectory ? 'Folder name' : 'File name',
      hintText: isDirectory
          ? 'Enter folder name'
          : 'Enter file name (e.g., main.dart)',
      confirmLabel: 'Create',
    );

    if (!context.mounted || result == null || result.isEmpty) return;

    final targetPath = p.join(parent.path, result);
    if (_files.exists(targetPath)) {
      MessageBox.showError(context, 'A $kind with this name already exists');
      return;
    }

    await _run(
      context,
      onRefresh,
      () => _files.create(targetPath, isDirectory: isDirectory),
      successMessage: 'Created $kind "$result"',
      failurePrefix: 'Failed to create $kind',
    );
  }

  /// Runs [operation], refreshes the tree and reports success or failure.
  Future<void> _run(
    BuildContext context,
    VoidCallback onRefresh,
    Future<void> Function() operation, {
    required String successMessage,
    required String failurePrefix,
  }) async {
    try {
      await operation();
      onRefresh();
      if (context.mounted) MessageBox.showSuccess(context, successMessage);
    } catch (e) {
      if (context.mounted) MessageBox.showError(context, '$failurePrefix: $e');
    }
  }
}
