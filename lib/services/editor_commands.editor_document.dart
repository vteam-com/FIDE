part of 'editor_commands.dart';

/// The editor's commands on the document it shows: formatting, saving
/// and closing it.
abstract interface class EditorDocument {
  /// Closes the active document.
  void close();

  /// Formats the active document's text, unsaved edits included, when it
  /// can be formatted and shows as code.
  Future<void> formatFile();

  /// Saves the active document to disk; completes once written.
  Future<void> save();
}
