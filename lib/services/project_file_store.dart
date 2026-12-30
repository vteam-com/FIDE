import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/project_search_hits.dart';
import 'package:fide/models/search_options.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/project_search_service.dart';
import 'package:path/path.dart' as p;

/// The files of the project at [root], listed, searched, read and written
/// by project-relative path; every path must lie inside [root].
///
/// `CodeEditAgent` edits through it, so tests give the agent an in-memory
/// store instead of a project on disk.
class ProjectFileStore {
  /// Creates the store of the project at [root], reading and writing its
  /// files with [reader], searching them with [searcher] and listing them
  /// with [walker].
  const ProjectFileStore(
    this.root, {
    required this.reader,
    required this.searcher,
    required this.walker,
  });

  /// What separates the words of a search, for the file names it ranks.
  static final RegExp _nonWord = RegExp(r'[^a-z0-9]+');

  /// Absolute path of the project.
  final String root;

  /// Reads and writes the files.
  final FileContentReader reader;

  /// Searches the files.
  final ProjectSearchService searcher;

  /// Lists the files.
  final ProjectFileWalker walker;

  /// The files under [folder] (relative to [root], `.` for all), relative
  /// to [root], at most [limit] of them, skipping those [ProjectFiles]
  /// ignores: the source folders' first, then the rest, each sorted.
  /// Listed in the order found, fMoney's 200 files were its documentation,
  /// macOS project and tests, without one of `lib`.
  ///
  /// Throws a [FormatException] when [folder] is outside the project.
  Future<List<String>> list(String folder, {required int limit}) async {
    final folderPath = resolve(folder);
    final sourceDirs = [
      for (final dir in _sourceDirsUnder(root))
        if (p.isWithin(folderPath, dir)) dir,
    ];
    final source = <String>[];
    final rest = <String>[];
    // Each walk stops at the limit, the source folders walked first, so
    // a large platform folder is walked only while room is left
    Future<void> walk(String dir, List<String> into) async {
      await for (final file in walker.walk(dir)) {
        if (source.length + rest.length >= limit) return;
        if (into == rest && sourceDirs.any((s) => p.isWithin(s, file.path))) {
          continue;
        }
        into.add(p.relative(file.path, from: root));
      }
    }

    for (final dir in sourceDirs) {
      await walk(dir, source);
    }
    await walk(folderPath, rest);
    return [...source..sort(), ...rest..sort()];
  }

  /// The project's source folders that exist, as [root] holds them.
  static List<String> _sourceDirsUnder(String root) => [
    for (final dir in ProjectPaths(root).sourceDirs)
      if (Directory(dir).existsSync()) dir,
  ];

  /// The text of the file at [path], or [FileContentReader.tooBigMessage]
  /// when it is too big to read whole: what a question reads.
  ///
  /// Throws a [FormatException] when [path] is outside the project and a
  /// [FileSystemException] when the file can't be read.
  Future<String> read(String path) async => reader.read(resolve(path));

  /// The whole text of the file at [path], whatever its size, as an edit
  /// writes it back: never the placeholder [read] gives.
  ///
  /// Throws as [read] does.
  Future<String> readToEdit(String path) async =>
      reader.readToEdit(resolve(path));

  /// The lines of the project's files holding [text], whatever its case,
  /// at most [limit] of them, each once, as `path:line: text` with the
  /// path relative to [root] and the text cut to
  /// [AppMetric.aiSearchLineChars].
  ///
  /// The hand-written Dart code comes first, then the other files of the
  /// source folders, then the rest, each led by the files whose name holds
  /// every word of [text]: searching fMoney for "language", the
  /// Xcode projects, a minified script, the generated localizations and
  /// the coverage report filled the 50 lines before its language menu,
  /// and gemma4, never shown the menu, changed nothing.
  Future<List<String>> search(String text, {required int limit}) async {
    final seen = <SourceLocation>{};
    List<SearchResult> unseen(ProjectSearchHits hits) => [
      for (final hit in hits.results)
        if (seen.add(hit.location)) hit,
    ];
    // The source folders searched first, so the search's own limit never
    // cuts their lines off for a minified script's; the rest only while
    // they leave room, as it comes last, never reading them again
    final sourceDirs = ProjectPaths(root).sourceDirs;
    final lines = unseen(await searcher.searchFolders(sourceDirs, text));
    if (lines.length < limit) {
      lines.addAll(
        unseen(await searcher.search(root, text, skipping: sourceDirs)),
      );
    }
    // A file named after what is searched comes first in its rank:
    // "dart analyze" filled the 50 lines before dart_analyzer.dart's
    final words = [
      for (final word in text.toLowerCase().split(_nonWord))
        if (word.isNotEmpty) word,
    ];
    bool isNamed(String path) {
      final name = p.basenameWithoutExtension(path).toLowerCase();
      return words.isNotEmpty && words.every(name.contains);
    }

    final ranks = <String, int>{
      for (final path in {for (final hit in lines) hit.location.path})
        path: (await _rankOf(path)).index,
    };
    final named = {for (final path in ranks.keys) path: isNamed(path)};
    int compare(SearchResult a, SearchResult b) {
      final byRank = ranks[a.location.path]! - ranks[b.location.path]!;
      if (byRank != 0) return byRank;
      final aNamed = named[a.location.path]!;
      return aNamed == named[b.location.path]! ? 0 : (aNamed ? -1 : 1);
    }

    // A stable sort, so each file's lines stay in order
    final ranked = lines.indexed.toList()
      ..sort((a, b) {
        final order = compare(a.$2, b.$2);
        return order != 0 ? order : a.$1 - b.$1;
      });
    return [
      for (final (_, hit) in ranked.take(limit))
        '${hit.location.shownIn(root)}: '
            '${hit.lineContent.trim().truncated(AppMetric.aiSearchLineChars)}',
    ];
  }

  /// The hand-written Dart files of the source folders holding [name] as
  /// a whole word, its case matched, relative to [root] and sorted: those
  /// that may declare it, however many other files use it.
  Future<List<String>> dartFilesNaming(String name) async {
    final hits = await searcher.searchFolders(
      ProjectPaths(root).sourceDirs,
      name,
      options: const SearchOptions(matchCase: true, wholeWord: true),
      // Only the files holding it are needed, never its lines
      limit: 0,
    );
    return [
      for (final path in hits.files.toSet())
        if (await ParsedSourceFile.readsAsHandWrittenDart(path))
          p.relative(path, from: root),
    ]..sort();
  }

  /// The hand-written Dart files under [folder] (relative to [root]),
  /// relative to [root] and sorted, skipping those [ProjectFiles] ignores.
  ///
  /// Throws a [FormatException] when [folder] is outside the project.
  Future<List<String>> dartFilesUnder(String folder) async => [
    await for (final file in walker.walk(
      resolve(folder),
      extension: FileExtension.dart,
    ))
      if (await ParsedSourceFile.readsAsHandWrittenDart(file.path))
        p.relative(file.path, from: root),
  ]..sort();

  /// Where the file at [path] comes in [search]'s lines.
  Future<_SearchRank> _rankOf(String path) async {
    if (await ParsedSourceFile.readsAsHandWrittenDart(path)) {
      return _SearchRank.handWritten;
    }
    return _sourceDirsUnder(root).any((dir) => p.isWithin(dir, path))
        ? _SearchRank.source
        : _SearchRank.other;
  }

  /// The absolute path of [path], relative to [root] or absolute inside it.
  ///
  /// Throws a [FormatException] for paths outside the project.
  String resolve(String path) {
    final resolved = p.normalize(p.join(root, path));
    if (resolved != p.normalize(root) && !p.isWithin(root, resolved)) {
      throw FormatException(EditorStrings.pathIsOutsideTheProject(path));
    }
    return resolved;
  }

  /// Whether [path], relative to [root], is a file of the project; false
  /// for a path outside it.
  Future<bool> exists(String path) async {
    final resolved = p.normalize(p.join(root, path));
    return p.isWithin(root, resolved) && await File(resolved).exists();
  }

  /// The bytes of the file at [path], whatever it holds; null when there
  /// is none.
  ///
  /// Throws a [FormatException] when [path] is outside the project.
  Future<Uint8List?> bytesOf(String path) async {
    final resolved = resolve(path);
    return await reader.exists(resolved) ? reader.readBytes(resolved) : null;
  }

  /// Puts the file at [path] back as [bytesOf] gave it: its [bytes], or
  /// deleted when it was none.
  ///
  /// Throws a [FormatException] when [path] is outside the project.
  Future<void> putBack(String path, Uint8List? bytes) async {
    final resolved = resolve(path);
    if (bytes != null) {
      await reader.writeBytes(resolved, bytes);
    } else if (await reader.exists(resolved)) {
      await reader.delete(resolved);
    }
  }

  /// Writes [content] to the file at [path], creating its folders.
  ///
  /// Throws a [FormatException] when [path] is outside the project.
  Future<void> write(String path, String content) async {
    await reader.write(resolve(path), content);
  }
}

/// Where a file's lines come in [ProjectFileStore.search], first to last.
enum _SearchRank {
  /// Hand-written Dart code, which a request is about.
  handWritten,

  /// Another file of a source folder: an ARB file, generated code.
  source,

  /// The rest: platform projects, scripts, reports.
  other,
}
