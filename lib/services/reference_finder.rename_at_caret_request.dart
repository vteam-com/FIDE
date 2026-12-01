part of 'reference_finder.dart';

/// Asks for the files renaming the declaration of the name at a caret
/// offset of a file to [newName] changes; see
/// [ReferenceFinder.renameAtCaret].
class RenameAtCaretRequest extends ReferenceRequest<Map<String, String>> {
  /// Creates the request renaming what the name at the caret [offset] of
  /// [filePath] declares or refers to, to [newName].
  const RenameAtCaretRequest(this.filePath, this.offset, this.newName);

  /// The file holding the name, as an absolute path, as saved.
  final String filePath;

  /// The name the declaration and its uses get.
  final String newName;

  /// Where the caret is in the saved file.
  final int offset;
}
