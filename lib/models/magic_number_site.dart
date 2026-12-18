/// A number fCheck's magic numbers check found: its file, its line and the
/// number as written, which a fix finds again in the file's code, as
/// fCheck tells no column.
class MagicNumberSite {
  /// Creates the site of [value] at [line] of the file at [path].
  const MagicNumberSite(this.path, this.line, this.value);

  /// The 1-based line holding the number.
  final int line;

  /// Absolute path of the file holding the number.
  final String path;

  /// The number as written, such as `16` or `0.5`.
  final String value;
}
