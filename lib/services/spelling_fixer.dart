import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/source/line_info.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_case.dart';
import 'package:fide/services/external_names.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/spelling_analyzer.dart';
import 'package:fide/services/spelling_checker.dart';

/// Replaces a misspelled word with its correction across a project's Dart
/// files, deterministically, keeping the casing of each occurrence.
///
/// A word matches where it starts a name or a part of one, as `avaiable`
/// in `avaiable` and `isAvaiable`, and not inside a longer word, as
/// `avaiables`. A name the project calls into without declaring it, in
/// the SDK or another package, is left as it is, so the code still calls
/// it, and so is a place the check skips (`// ignore: fcheck_spelling`),
/// such as a dummy key a test holds, and every key or certificate in PEM
/// armor.
class SpellingFixer {
  /// Creates the fixer.
  const SpellingFixer();

  /// The new content of each file the Spelling check reads in the project
  /// at [projectPath] that has [word] in it, by absolute path, with
  /// [replacement] in its place; files without [word], and those over
  /// [FileContentReader.maxFileSize], are left out. Planned off the UI
  /// thread, as it reads the whole project.
  Future<Map<String, String>> plan(
    String projectPath,
    String word,
    String replacement,
  ) => Isolate.run(() => planIn(projectPath, word, replacement));

  /// [plan], run on the calling thread.
  static Map<String, String> planIn(
    String projectPath,
    String word,
    String replacement,
  ) {
    final lowercase = word.toLowerCase();
    // Only a file holding the word can change, and only such a file can
    // declare or use a name holding it: the names the project calls into
    // are read from them alone, the same for every name a match is in
    final contents = {
      for (final path in SpellingAnalyzer.checkedFiles(projectPath))
        if (_read(path) case final text?
            when text.toLowerCase().contains(lowercase))
          path: text,
    };
    final external = ExternalNames.of(
      contents,
      ownPackage: ProjectConfigReader.packageNameIn(projectPath),
    );
    final changed = <String, String>{};
    for (final MapEntry(key: path, value: text) in contents.entries) {
      final skipped = SpellingAnalyzer.skippedLines(path, text);
      if (skipped == null) continue;
      final updated = _replace(text, word, replacement, external, skipped);
      if (updated != text) changed[path] = updated;
    }
    return changed;
  }

  /// The text of the file at [path]; null when it is over
  /// [FileContentReader.maxFileSize], as the editor doesn't open it.
  static String? _read(String path) {
    final file = File(path);
    return file.lengthSync() > FileContentReader.maxFileSize
        ? null
        : file.readAsStringSync();
  }

  /// [text] with each match of [word] replaced by [replacement], but in
  /// the names of [external], on the 1-based lines of [skipped] and in
  /// the keys and certificates in PEM armor.
  static String _replace(
    String text,
    String word,
    String replacement,
    Set<String> external,
    Set<int> skipped,
  ) {
    final lineInfo = LineInfo.fromContent(text);
    final pems = SpellingChecker.pemBlocksIn(text).toList();
    final kept = [
      for (final name in SpellingChecker.namePattern.allMatches(text))
        if (external.contains(name[0])) name,
    ];
    final matches = RegExp(RegExp.escape(word), caseSensitive: false)
        .allMatches(text)
        .where((match) => _isWhole(text, match.start, match.end))
        .where((match) => !skipped.contains(lineInfo.lineAt(match.start)))
        .where(
          (match) => !pems.any(
            (pem) => match.start >= pem.start && match.end <= pem.end,
          ),
        )
        .where(
          (match) => !kept.any(
            (name) => match.start >= name.start && match.end <= name.end,
          ),
        )
        .toList();
    if (matches.isEmpty) return text;
    final out = StringBuffer();
    var last = 0;
    for (final match in matches) {
      out
        ..write(text.substring(last, match.start))
        ..write(_casedLike(match.group(0)!, replacement));
      last = match.end;
    }
    return (out..write(text.substring(last))).toString();
  }

  /// Whether the match at [start] to [end] of [text] is a whole word or a
  /// whole part of a name: not preceded by a letter, unless it starts a
  /// camelCase part, and not followed by a lowercase letter.
  static bool _isWhole(String text, int start, int end) {
    final before = start == 0 ? '' : text[start - 1];
    final first = text[start];
    final startsPart =
        first == first.toUpperCase() && first != first.toLowerCase();
    if (_isLetter(before) && !startsPart) return false;
    final after = end < text.length ? text[end] : '';
    return !_isLowercase(after);
  }

  /// [replacement] in the casing of [matched]: all capitals, a capital
  /// first letter, or lowercase.
  static String _casedLike(String matched, String replacement) {
    if (matched.length > 1 && matched == matched.toUpperCase()) {
      return replacement.toUpperCase();
    }
    if (matched.isCapitalized) return replacement.capitalized;
    return replacement;
  }

  static bool _isLetter(String char) =>
      char.isNotEmpty && char.toLowerCase() != char.toUpperCase();

  static bool _isLowercase(String char) =>
      _isLetter(char) && char == char.toLowerCase();
}
