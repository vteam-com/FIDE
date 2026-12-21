part of 'outline_parser.dart';

/// The [OutlineParser] of each file type, by extension, kept apart from
/// the parsers so a new type only adds an entry here.
class OutlineParsers {
  /// Creates the registry of [_byExtension], each extension lowercase and
  /// without its dot.
  const OutlineParsers(this._byExtension);

  /// The parsers FIDE outlines files with.
  static const OutlineParsers standard = OutlineParsers({
    FileExtension.dart: DartOutlineParser(),
    FileExtension.md: MarkdownOutlineParser(),
    FileExtension.markdown: MarkdownOutlineParser(),
    FileExtension.yaml: YamlOutlineParser(),
    FileExtension.yml: YamlOutlineParser(),
  });

  /// Parsers by file extension.
  final Map<String, OutlineParser> _byExtension;

  /// The parser for [filePath]'s type, or null when it has no outline.
  OutlineParser? forFile(String filePath) =>
      _byExtension[fileExtensionOf(filePath)];
}
