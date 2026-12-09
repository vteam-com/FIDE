import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_stamp.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';

/// Counts the lines of untracked files, which Git's diffs don't, keeping
/// each count while its file keeps its modification time and size: a
/// reload of the Git panel reads only the files that changed since.
class UntrackedLineCounter {
  final FileContentReader _reader;
  final FileEntryService _entries;

  /// Line counts of the files already read, by absolute path, with the
  /// stamp they were read at.
  final Map<String, ({FileStamp stamp, int lines})> _lineCounts = {};

  /// Creates a counter reading files with [reader] and their stamps with
  /// [entries].
  UntrackedLineCounter({
    this._reader = const FileContentReader(),
    this._entries = const FileEntryService(),
  });

  /// Lines of the file at [filePath]; zero when it is missing, a folder,
  /// too big to load or binary, as `git diff --numstat` counts binary
  /// files.
  ///
  /// A file unchanged since it was last counted (same modification time and
  /// size) isn't read again.
  Future<int> linesOf(String filePath) async {
    final stamp = await _entries.stamp(filePath);
    if (stamp == null) return 0;
    final cached = _lineCounts[filePath];
    if (cached != null && cached.stamp == stamp) return cached.lines;
    final lines = await _countLines(filePath);
    if (_lineCounts.length >= AppMetric.gitLineCountCacheLimit) {
      _lineCounts.clear();
    }
    _lineCounts[filePath] = (stamp: stamp, lines: lines);
    return lines;
  }

  /// Lines of the text file at [filePath]; zero when it is too big to load
  /// or isn't text.
  Future<int> _countLines(String filePath) async {
    try {
      return (await _reader.tryRead(filePath))?.split('\n').length ?? 0;
    } on FileSystemException {
      // Not UTF-8 text, such as an image
      return 0;
    }
  }
}
