/// Commands the app shell (menus, shortcuts, panels) sends to the editor.
///
/// Implemented by the mounted editor and by `ActiveEditor`, which routes
/// each call to whichever editor is currently attached.
abstract interface class EditorCommands {
  /// Closes the active document.
  void close();

  /// Selects the next search match.
  void findNext();

  /// Selects the previous search match.
  void findPrevious();

  /// Shows where the project declares the name at the caret, the caret on
  /// its name, or says why it can't; completes once shown.
  Future<void> goToDefinition();

  /// Opens the light bulb's menu at the caret: what to do with the name
  /// there and its file.
  void showActions();

  /// Opens the in-editor search bar and focuses it, starting from the
  /// selected text when there is a [searchSeed].
  void openSearch();

  /// Moves the caret to [lineNumber] (1-based) and [column], and focuses it.
  void navigateToLine(int lineNumber, {int column = 1});

  /// Saves the active document to disk; completes once written.
  Future<void> save();

  /// Shows [filePath]'s changes since the last commit side by side, as
  /// the editor header's Show Diff View does, when it is the document
  /// shown; false, doing nothing, when it is not.
  bool showDiffOf(String filePath);

  /// The selected text a search should start with, or empty when nothing
  /// usable is selected.
  String get searchSeed;
}
