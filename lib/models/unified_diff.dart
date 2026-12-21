import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_declaration_line.dart';

part 'unified_diff.diff_line.dart';
part 'unified_diff.file_diff.dart';

/// Changes as Git prints them, `git diff --stat` followed by the unified
/// diff, read into the stat and each file's lines.
class UnifiedDiff {
  /// Reads [changes], `git diff --stat` followed by the unified diff.
  UnifiedDiff(String changes) {
    final start = changes.startsWith(_fileHeader)
        ? 0
        : changes.indexOf('\n$_fileHeader');
    // Only its end trimmed: git indents each of its lines
    stat = (start == -1 ? changes : changes.substring(0, start)).trimRight();
    if (start == -1) return;
    FileDiff? file;
    for (final line in changes.substring(start).trim().split('\n')) {
      if (line.startsWith(_fileHeader)) {
        file = FileDiff(line);
        files.add(file);
      } else {
        file?.read(line);
      }
    }
  }

  /// The line starting each file's diff.
  static const String _fileHeader = 'diff --git ';

  /// Each file's diff, in the order Git prints them.
  final List<FileDiff> files = [];

  /// The `git diff --stat` before the diff, its end trimmed.
  late final String stat;
}
