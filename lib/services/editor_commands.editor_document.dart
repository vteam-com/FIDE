part of 'editor_commands.dart';

/// The editor's commands on the document it shows: saving and closing it.
abstract interface class EditorDocument {
  /// Closes the active document.
  void close();

  /// Saves the active document to disk; completes once written.
  Future<void> save();
}
