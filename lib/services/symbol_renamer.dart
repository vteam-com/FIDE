/// Renames a declaration of a project and every use of it, through the
/// resolved analysis of the project, without writing.
abstract interface class SymbolRenamer {
  /// New contents of every file that renaming the declaration at [line]
  /// and [column] of [filePath] to [newName] changes: the declaration and
  /// each use (for a field, also its `this.` parameters and their named
  /// arguments). Nothing is written.
  ///
  /// Throws when no declaration starts there, when [newName] isn't a Dart
  /// name, or when the renamed code would have more compile errors.
  Future<Map<String, String>> rename({
    required String filePath,
    required int line,
    required int column,
    required String newName,
  });

  /// [rename] for the declaration of the name at the caret [offset] of
  /// [filePath], as saved: the name declared there or the one it refers
  /// to. Throws when no name is there or the project doesn't declare it,
  /// and as [rename] does.
  Future<Map<String, String>> renameAtCaret({
    required String filePath,
    required int offset,
    required String newName,
  });
}
