import 'package:fide/models/file_extension.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/spelling_ignores.dart';

/// Plans Ignore in Code: writes the `// ignore: fcheck_spelling` comment
/// making the Spelling check skip each place of a word, such as a dummy
/// key a test holds, rather than listing the word as right everywhere;
/// and Ignore, skipping whole the files holding the words a box shows.
class SpellingIgnorer {
  /// Creates the planner reading the files with [reader].
  const SpellingIgnorer({required this.reader});

  /// Reads the files the places are in.
  final FileContentReader reader;

  /// The new content of each Dart file among [places], by absolute path,
  /// with the comments skipping its places; files whose places the check
  /// skips already, ARB files, which hold no comment, and those too big to
  /// open are left out.
  Future<Map<String, String>> plan(Iterable<SourceLocation> places) => _planned(
    places,
    (path, content, lines) => SpellingIgnores.ignoringAll(path, content, lines),
  );

  /// The new content of each Dart file among [places], by absolute path,
  /// skipped whole by the comment atop it, the comments skipping one of
  /// its lines dropped; files the check skips already, ARB files and
  /// those too big to open left out.
  Future<Map<String, String>> planFiles(Iterable<SourceLocation> places) =>
      _planned(
        places,
        (path, content, _) => SpellingIgnores.ignoringFile(path, content),
      );

  /// The content [rewrite] gives each Dart file among [places], from its
  /// path, its content and the lines of its places, by absolute path,
  /// when it changes; files too big to open left out.
  Future<Map<String, String>> _planned(
    Iterable<SourceLocation> places,
    String Function(String path, String content, Set<int> lines) rewrite,
  ) async {
    final linesByPath = <String, Set<int>>{};
    for (final place in places) {
      if (fileExtensionOf(place.path) != FileExtension.dart) continue;
      linesByPath.putIfAbsent(place.path, () => {}).add(place.line);
    }
    final changed = <String, String>{};
    for (final MapEntry(key: path, value: lines) in linesByPath.entries) {
      final content = await reader.tryRead(path);
      if (content == null) continue;
      final updated = rewrite(path, content, lines);
      if (updated != content) changed[path] = updated;
    }
    return changed;
  }
}
