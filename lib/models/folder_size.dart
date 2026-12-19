import 'package:path/path.dart' as p;

/// A file or folder on disk and the bytes it takes, everything under a
/// folder counted.
class FolderSize {
  /// Creates the size of the file or folder at [path].
  const FolderSize(this.path, this.bytes);

  /// The file or folder, as an absolute path.
  final String path;

  /// The bytes it takes, its files' sizes summed under a folder.
  final int bytes;

  /// Its name, the last part of [path].
  String get name => p.basename(path);

  @override
  bool operator ==(Object other) =>
      other is FolderSize && other.path == path && other.bytes == bytes;

  @override
  int get hashCode => Object.hash(path, bytes);
}
