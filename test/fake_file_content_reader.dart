import 'dart:io';

import 'package:fide/services/file_content_reader.dart';

/// A [FileContentReader] keeping the files in memory, by absolute path,
/// recording each file read.
class FakeFileContentReader extends FileContentReader {
  /// Reads the files in [files], and those missing there on disk when
  /// [readsDisk].
  FakeFileContentReader({this.readsDisk = false});

  /// Whether a file missing from [files] is read on disk.
  final bool readsDisk;

  /// The files' text, by absolute path.
  final Map<String, String> files = {};

  /// The path of each file read as text, in order.
  final List<String> reads = [];

  /// How many times [writeSync] was called.
  int syncWrites = 0;

  /// Whether [write] fails, as on a read-only disk.
  bool failWrites = false;

  @override
  Future<bool> exists(String filePath) async => files.containsKey(filePath);

  /// Never too big in memory: [read] gives the same text, through this.
  @override
  Future<String?> tryRead(String filePath) async {
    reads.add(filePath);
    final content = files[filePath];
    if (content == null && readsDisk) return super.tryRead(filePath);
    return content!;
  }

  @override
  Future<String> readToEdit(String filePath) async => files[filePath]!;

  @override
  Future<void> write(String filePath, String content) async {
    if (failWrites) throw const FileSystemException('read only');
    files[filePath] = content;
  }

  @override
  Future<void> delete(String filePath) async {
    files.remove(filePath);
  }

  @override
  void writeSync(String filePath, String content) {
    syncWrites++;
    files[filePath] = content;
  }
}
