part of 'localization_data.dart';

/// Represents a parsed ARB localization file, identified by its language code and keyed entries.
class ArbFile {
  final String path;
  final String languageCode;
  final Map<String, ArbEntry> entries;

  /// The line of each message key, from 1, for opening the file there.
  final Map<String, int> keyLines;

  ArbFile({
    required this.path,
    required this.languageCode,
    required this.entries,
    this.keyLines = const {},
  });

  /// The line [key] is on, from 1; the first line when it isn't known.
  int lineOf(String key) => keyLines[key] ?? 1;

  /// [languageCode] of a file whose name has no `_<locale>` suffix.
  static const String unknownLanguageCode = 'unknown';

  /// The locales of [files], sorted.
  static List<String> localesOf(Iterable<ArbFile> files) =>
      [for (final file in files) file.languageCode]..sort();
}
