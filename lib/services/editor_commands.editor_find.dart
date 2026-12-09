part of 'editor_commands.dart';

/// The editor's in-file search commands.
abstract interface class EditorFind {
  /// The selected text a search should start with, or empty when nothing
  /// usable is selected.
  String get searchSeed;

  /// Selects the next search match.
  void findNext();

  /// Selects the previous search match.
  void findPrevious();

  /// Opens the in-editor search bar and focuses it, starting from the
  /// selected text when there is a [searchSeed].
  void openSearch();
}
