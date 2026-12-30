import 'dart:io';

import 'package:fide/models/file_stamp.dart';
import 'package:path/path.dart' as p;

/// Creates, renames and deletes files and folders for the project trees,
/// and tells whether they exist and when a file last changed.
///
/// Kept apart from the tree panels' dialogs so the file-system side can be
/// replaced in tests and reused without a `BuildContext`.
class FileEntryService {
  /// Creates a stateless service.
  const FileEntryService();

  /// Creates an empty file, or a folder when [isDirectory], at [targetPath],
  /// along with any missing parents.
  Future<void> create(String targetPath, {required bool isDirectory}) async {
    if (isDirectory) {
      await Directory(targetPath).create(recursive: true);
    } else {
      await File(targetPath).create(recursive: true);
    }
  }

  /// Deletes the file or folder (with its contents) at [entryPath].
  Future<void> delete(String entryPath, {required bool isDirectory}) async {
    if (isDirectory) {
      await Directory(entryPath).delete(recursive: true);
    } else {
      await File(entryPath).delete();
    }
  }

  /// Whether a file or folder already exists at [entryPath].
  bool exists(String entryPath) {
    return FileSystemEntity.typeSync(entryPath) !=
        FileSystemEntityType.notFound;
  }

  /// The modification time and size of the file at [filePath]; null when
  /// no file is there, nothing or a folder.
  Future<FileStamp?> stamp(String filePath) async {
    final stat = await FileStat.stat(filePath);
    return stat.type == FileSystemEntityType.file ? stat.stamp : null;
  }

  /// Copies the file at [filePath] to [copyPath], replacing any file there.
  Future<void> copy(String filePath, String copyPath) async {
    await File(filePath).copy(copyPath);
  }

  /// Creates a new, empty folder in the system's temporary folder, or in
  /// the folder [within], created when missing, its name starting with
  /// [prefix], and returns its path; delete it with [delete] once done.
  Future<String> createTempFolder(String prefix, {String? within}) async {
    final parent = within == null
        ? Directory.systemTemp
        : await Directory(within).create(recursive: true);
    return (await parent.createTemp(prefix)).path;
  }

  /// Whether a folder exists at [folderPath].
  bool folderExists(String folderPath) {
    return FileSystemEntity.isDirectorySync(folderPath);
  }

  /// Moves the file or folder at [entryPath] to [newPath], creating any
  /// missing parents of [newPath].
  Future<void> rename(
    String entryPath,
    String newPath, {
    required bool isDirectory,
  }) async {
    await Directory(p.dirname(newPath)).create(recursive: true);
    if (isDirectory) {
      await Directory(entryPath).rename(newPath);
    } else {
      await File(entryPath).rename(newPath);
    }
  }
}
