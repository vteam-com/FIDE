import 'package:fide/models/file_extension.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/spelling_ignores.dart';

/// Plans Ignore in Code: writes the `// ignore: fcheck_spelling` comment
/// making the Spelling check skip each place of a word, such as a dummy
/// key a test holds, rather than listing the word as right everywhere.
class SpellingIgnorer {
  /// Creates the planner reading the files with [reader].
  const SpellingIgnorer({required this.reader});

  /// Reads the files the places are in.
  final FileContentReader reader;

  /// The new content of each Dart file among [places], by absolute path,
  /// with the comments skipping its places; files whose places the check
  /// skips already, ARB files, which hold no comment, and those too big to
  /// open are left out.
  Future<Map<String, String>> plan(Iterable<SourceLocation> places) async {
    final linesByPath = <String, Set<int>>{};
    for (final place in places) {
      if (fileExtensionOf(place.path) != FileExtension.dart) continue;
      linesByPath.putIfAbsent(place.path, () => {}).add(place.line);
    }
    final changed = <String, String>{};
    for (final MapEntry(key: path, value: lines) in linesByPath.entries) {
      final content = await reader.tryRead(path);
      if (content == null) continue;
      final updated = SpellingIgnores.ignoringAll(path, content, lines);
      if (updated != content) changed[path] = updated;
    }
    return changed;
  }
}
