/// A file of the project over the large-file threshold.
class LargeFile {
  /// Creates the file at [path], of [bytes].
  const LargeFile(this.path, this.bytes);

  /// How many bytes the file holds.
  final int bytes;

  /// The file's path, relative to the project folder.
  final String path;
}
