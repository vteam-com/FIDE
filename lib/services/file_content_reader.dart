import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/core_constants.dart';

/// Reads and writes the content of project files: text, for the editor
/// refusing files too big to show ([read], [tryRead]), whole for an edit
/// ([readToEdit]), and bytes; deletes the files a project-wide edit
/// moves.
///
/// Kept apart from the tree models so they stay plain data, and next to
/// `FileEntryService`, which creates, renames and deletes the entries the
/// user picks.
/// Notifiers and widgets go through it instead of `dart:io` so tests can
/// fake the disk.
class FileContentReader {
  /// Creates a stateless reader.
  const FileContentReader();

  /// The largest file read as text, in bytes.
  static const int maxFileSize = AppMetric.bytesPerMegabyte;

  /// What [read] returns in place of a file over [maxFileSize].
  static const String tooBigMessage = '// file too big to load';

  /// Whether a file exists at [filePath].
  Future<bool> exists(String filePath) => File(filePath).exists();

  /// Whether the file at [filePath] is at most [maxFileSize] bytes.
  Future<bool> isWithinMaxSize(String filePath) async {
    return await File(filePath).length() <= maxFileSize;
  }

  /// The text of the file at [filePath], or [tooBigMessage] when it is
  /// over [maxFileSize].
  ///
  /// Throws a [FileSystemException] when it can't be read as UTF-8 text.
  Future<String> read(String filePath) async {
    return await tryRead(filePath) ?? tooBigMessage;
  }

  /// The whole text of the file at [filePath], whatever its size, for an
  /// edit written back over it: never [tooBigMessage], which would replace
  /// the file; [maxFileSize] only spares the editor showing it.
  ///
  /// Throws a [FileSystemException] when it can't be read as UTF-8 text.
  Future<String> readToEdit(String filePath) => File(filePath).readAsString();

  /// The bytes of the file at [filePath], whatever its size.
  ///
  /// Throws a [FileSystemException] when it is missing.
  Future<Uint8List> readBytes(String filePath) => File(filePath).readAsBytes();

  /// The text of the file at [filePath]; null when it is over
  /// [maxFileSize].
  ///
  /// Throws a [FileSystemException] when it can't be read as UTF-8 text.
  Future<String?> tryRead(String filePath) async {
    if (!await isWithinMaxSize(filePath)) return null;
    return File(filePath).readAsString();
  }

  /// Writes [content] as UTF-8 text to [filePath], creating its folders.
  Future<void> write(String filePath, String content) async {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  /// Writes [bytes] to [filePath], creating its folders.
  Future<void> writeBytes(String filePath, Uint8List bytes) async {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  /// Deletes the file at [filePath], moved by a project-wide edit, then
  /// its folder when that is left empty.
  Future<void> delete(String filePath) async {
    final file = File(filePath);
    await file.delete();
    final folder = file.parent;
    if (await folder.list().isEmpty) await folder.delete();
  }

  /// [write] without waiting, for a caller that is closing and can't.
  void writeSync(String filePath, String content) {
    File(filePath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(content);
  }
}
