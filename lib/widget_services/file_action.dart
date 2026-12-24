import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/folder_view.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart' as panel_actions;
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/desktop_shell.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// What can be done with a file or folder wherever it shows: the one list
/// behind the project trees' context menu and the buttons under a file's
/// details, so each action reads and works the same everywhere.
enum FileAction {
  /// Opens the file in FIDE's editor, from the center view showing.
  open(AppStrings.openInFide),

  /// Opens the file in the app the system opens its type with.
  openWithDefaultApp(EditorStrings.openInDefaultApp),

  /// Shows the file in FIDE's Explorer.
  revealInExplorer(EditorStrings.revealInFideExplorer),

  /// Shows the file in FIDE's Explorer, in its Organized view.
  revealInOrganized(EditorStrings.revealInFideOrganized),

  /// Shows the file's first finding in FIDE's Analyzer tab.
  revealInAnalyzer(EditorStrings.revealInFideAnalyzer),

  /// Shows the file or folder in the system's file manager.
  revealInFileManager(EditorStrings.revealIn),

  /// Copies the full path.
  copyFullPath(EditorStrings.copyFullPath, isCopy: true),

  /// Copies the path from the project's folder.
  copyRelativePath(EditorStrings.copyRelativePath, isCopy: true),

  /// Copies the name.
  copyName(EditorStrings.copyName, isCopy: true);

  const FileAction(this._label, {this.isCopy = false});

  final String _label;

  /// Icon shown before the label: a reveal in FIDE shows its tab's glyph,
  /// every copy [AppIcon.copy].
  IconData get icon => switch (this) {
    open => AppIcon.openInFide,
    openWithDefaultApp => Icons.open_in_new,
    revealInExplorer => LeftPanelTab.folder.icon,
    revealInOrganized => FolderView.organized.icon,
    // The Analyzer tab draws a glyph, never an image
    revealInAnalyzer => RightPanelTab.analyzer.icon!,
    revealInFileManager => Icons.desktop_mac_outlined,
    copyFullPath || copyRelativePath || copyName => AppIcon.copy,
  };

  /// Whether the action copies something about the file to the clipboard.
  final bool isCopy;

  /// The label, naming [shell]'s file manager for [revealInFileManager].
  String labelIn(DesktopShell shell) =>
      this == revealInFileManager ? '$_label ${shell.fileManagerName}' : _label;

  /// Whether the action applies to the entry at [path], a folder when
  /// [isDirectory], in the project at [projectPath]: only files open, only
  /// the project's entries have a relative path, and only the files
  /// among [analyzerFiles], those the Analyzer tab lists, show there.
  bool appliesTo(
    String path, {
    required bool isDirectory,
    required String? projectPath,
    required Iterable<String> analyzerFiles,
  }) => switch (this) {
    open || openWithDefaultApp => !isDirectory,
    revealInAnalyzer => !isDirectory && analyzerFiles.contains(path),
    copyRelativePath ||
    revealInOrganized => projectPath != null && p.isWithin(projectPath, path),
    _ => true,
  };

  /// Whether the project trees' context menu offers the action: revealing
  /// an entry in FIDE's trees is for entries shown elsewhere, its findings
  /// in the Analyzer tab for any.
  bool get inProjectTrees => !isRevealInFide;

  /// Whether the action shows the entry in one of FIDE's project trees.
  bool get isRevealInFide =>
      this == revealInExplorer || this == revealInOrganized;

  /// The menu entry running the action on the entry at [path], a folder
  /// when [isDirectory], as every menu of file actions shows it.
  IconMenuItem<VoidCallback> menuItem(
    BuildContext context,
    WidgetRef ref,
    String path, {
    bool isDirectory = false,
  }) => IconMenuItem(
    value: () => run(context, ref, path, isDirectory: isDirectory),
    icon: icon,
    label: labelIn(ref.read(desktopShellProvider)),
  );

  /// The menu of the entry on disk at [path] that is neither text to open
  /// nor shown in FIDE's trees, such as a built app or a folder measured:
  /// Reveal in the file manager, selecting it in its folder (opening a
  /// macOS app bundle would launch it), then its copies, its path from the
  /// project only within [projectPath].
  static List<PopupMenuEntry<VoidCallback>> onDiskMenu(
    BuildContext context,
    WidgetRef ref,
    String path, {
    required String? projectPath,
  }) {
    return [
      for (final action in values)
        if ((action == revealInFileManager || action.isCopy) &&
            action.appliesTo(
              path,
              isDirectory: false,
              projectPath: projectPath,
              analyzerFiles: const [],
            ))
          action.menuItem(context, ref, path),
    ];
  }

  /// Runs the action on the entry at [path], a folder when [isDirectory];
  /// tells the user when it fails.
  Future<void> run(
    BuildContext context,
    WidgetRef ref,
    String path, {
    bool isDirectory = false,
  }) async {
    switch (this) {
      case open:
        openFile(ref.read, path);
      case openWithDefaultApp:
        await _orShowError(
          context,
          path,
          EditorStrings.openVerb,
          () => ref.read(desktopShellProvider).openWithDefaultApp(path),
        );
      case revealInExplorer:
        panel_actions.revealInExplorer(ref.read, path);
      case revealInOrganized:
        panel_actions.revealInOrganized(ref.read, path);
      case revealInAnalyzer:
        panel_actions.revealInAnalyzer(ref.read, path);
      case revealInFileManager:
        final shell = ref.read(desktopShellProvider);
        await _orShowError(
          context,
          path,
          EditorStrings.revealVerb,
          () => isDirectory
              ? shell.revealInFileManager(path)
              : shell.revealFile(path),
        );
      case copyFullPath:
        MessageBox.copyToClipboard(
          context,
          path,
          confirmation: EditorStrings.fullPathCopied,
        );
      case copyRelativePath:
        final projectPath = ref.read(currentProjectPathProvider);
        if (projectPath == null) return;
        MessageBox.copyToClipboard(
          context,
          ProjectPaths(projectPath).relativeOf(path),
          confirmation: EditorStrings.relativePathCopied,
        );
      case copyName:
        MessageBox.copyToClipboard(
          context,
          p.basename(path),
          confirmation: EditorStrings.nameCopied,
        );
    }
  }

  /// Runs [action], telling the user when the command it runs can't start
  /// to [verb] [path].
  static Future<void> _orShowError(
    BuildContext context,
    String path,
    String verb,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on ProcessException catch (e) {
      if (context.mounted) {
        MessageBox.showError(
          context,
          ReadableError.failed('$verb ${p.basename(path)}', e),
        );
      }
    }
  }
}
