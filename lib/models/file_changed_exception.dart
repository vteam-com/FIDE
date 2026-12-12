/// A file a change was planned from changed before the change was
/// written, as when it was edited meanwhile: nothing was written, and
/// trying again plans from its new text.
class FileChangedException implements Exception {
  /// Creates the refusal, saying [message].
  const FileChangedException(this.message);

  /// Why nothing was written, as people read it.
  final String message;

  @override
  String toString() => message;
}
