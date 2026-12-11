part of 'source_fix.dart';

/// One replacement a [SourceFix] makes: the [original] code at [offset] in
/// the file at [path] becomes [replacement], importing [importUri] into
/// the file when the replacement names something it doesn't import yet.
class SourceEdit extends TextEdit {
  /// Creates the replacement of [original], at [offset] in [path], by
  /// [replacement].
  const SourceEdit(
    this.path,
    int offset,
    this.original,
    String replacement, {
    this.importUri,
  }) : super(offset, original.length, replacement);

  /// Library the file must import for [replacement] to resolve; null
  /// when it already does.
  final String? importUri;

  /// The code replaced, as it was when reviewed: the edit is refused when
  /// the file no longer has it at [offset].
  final String original;

  /// Project-relative path of the file.
  final String path;

  @override
  int get hashCode => Object.hash(super.hashCode, path, importUri);

  @override
  bool operator ==(Object other) =>
      other is SourceEdit &&
      super == other &&
      other.path == path &&
      other.importUri == importUri;
}
