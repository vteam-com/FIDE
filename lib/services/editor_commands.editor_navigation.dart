part of 'editor_commands.dart';

/// The editor's commands moving the caret or the view: to a line, to a
/// definition, or to a file's diff.
abstract interface class EditorNavigation {
  /// Shows where the project declares the name at the caret, the caret on
  /// its name, or says why it can't; completes once shown.
  Future<void> goToDefinition();

  /// Moves the caret to [lineNumber] (1-based) and [column], and focuses it.
  void navigateToLine(int lineNumber, {int column = 1});

  /// Shows [filePath]'s changes since the last commit side by side, as
  /// the editor header's Show Diff View does, when it is the document
  /// shown; false, doing nothing, when it is not.
  bool showDiffOf(String filePath);
}
