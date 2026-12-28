import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/quick_open_dialog.dart';
import 'package:fide/models/palette_entry.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the palette over the loaded project's files, open tabs first, and
/// [commands], then opens the file or runs the command chosen; over the
/// [commands] alone without a project, or unless [withFiles].
Future<void> openPalette(
  BuildContext context,
  WidgetRef ref, {
  required List<PaletteCommand> commands,
  bool withFiles = true,
}) async {
  final root = withFiles ? ref.read(currentProjectRootProvider) : null;
  // Open tabs first, the way VS Code lists recently opened files first
  final openFiles = {
    for (final document in ref.read(openDocumentsProvider).documents)
      document.filePath,
  };
  final projectFiles = root == null
      ? const <String>[]
      : ProjectFiles.under(root);
  final chosen = await QuickOpenDialog.show(
    context,
    rootPath: root?.path ?? '',
    files: [
      ...projectFiles.where(openFiles.contains),
      ...projectFiles.where((file) => !openFiles.contains(file)),
    ],
    commands: commands,
  );
  switch (chosen) {
    case PaletteFile(:final path):
      openFile(ref.read, path);
    case PaletteCommand(:final run):
      run();
    case null:
  }
}

/// Open File: picks any file with the platform's file dialog, starting in
/// the project folder, and opens it; does nothing without a project.
Future<void> pickAndOpenFile(WidgetRef ref) async {
  final projectPath = ref.read(currentProjectPathProvider);
  if (projectPath == null) return;

  final picked = await FilePicker.pickFile(
    dialogTitle: EditorStrings.openFile,
    initialDirectory: projectPath,
  );
  final path = picked?.path;
  if (path != null) openFile(ref.read, path);
}
