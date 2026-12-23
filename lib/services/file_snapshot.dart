import 'dart:io';

import 'package:fide/services/project_config_reader.dart';

/// The content of files as they were before a change, to put them back
/// when the change fails: [take] reads them, [restore] writes them again
/// and deletes those that did not exist.
class FileSnapshot {
  const FileSnapshot._(this._contents);

  /// The content of each file by path; null for a file that did not
  /// exist.
  final Map<String, String?> _contents;

  /// The paths of the files read, those that did not exist included.
  Iterable<String> get paths => _contents.keys;

  /// Reads each of [paths], noting the files that do not exist.
  static Future<FileSnapshot> take(Iterable<String> paths) async {
    final contents = <String, String?>{};
    for (final path in paths) {
      contents[path] = await const ProjectConfigReader().readIfExists(path);
    }
    return FileSnapshot._(contents);
  }

  /// Whether the file at [path] was read.
  bool contains(String path) => _contents.containsKey(path);

  /// The content the file at [path] had; null when it did not exist or
  /// was not read.
  String? contentOf(String path) => _contents[path];

  /// The paths of the files read that changed since: written, created or
  /// deleted.
  Future<List<String>> changedPaths() async => [
    for (final MapEntry(key: path, value: content) in _contents.entries)
      if (await const ProjectConfigReader().readIfExists(path) != content) path,
  ];

  /// Writes every file read that changed since as it was, and deletes
  /// those that did not exist; a file left as it was is not touched.
  Future<void> restore() async {
    for (final path in await changedPaths()) {
      final file = File(path);
      if (_contents[path] case final content?) {
        await file.writeAsString(content);
      } else if (await file.exists()) {
        await file.delete();
      }
    }
  }
}
