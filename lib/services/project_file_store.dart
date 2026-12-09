import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_search_service.dart';
import 'package:path/path.dart' as p;

/// The files of the project at [root], listed, searched, read and written
/// by project-relative path; every path must lie inside [root].
///
/// `CodeEditAgent` edits through it, so tests give the agent an in-memory
/// store instead of a project on disk.
class ProjectFileStore {
  /// Creates the store of the project at [root], reading and writing its
  /// files with [reader] and searching them with [searcher].
  const ProjectFileStore(
    this.root, {
    this.reader = const FileContentReader(),
    this.searcher = const ProjectSearchService(),
  });

  /// Absolute path of the project.
  final String root;

  /// Reads and writes the files.
  final FileContentReader reader;

  /// Searches the files.
  final ProjectSearchService searcher;

  /// The files under [folder] (relative to [root], `.` for all), relative
  /// to [root], at most [limit] of them, skipping those [ProjectFiles]
  /// ignores: the source folders' first, then the rest, each sorted.
  /// Listed in the order found, fMoney's 200 files were its documentation,
  /// macOS project and tests, without one of `lib`.
  ///
  /// Throws a [FormatException] when [folder] is outside the project.
  Future<List<String>> list(String folder, {required int limit}) async {
    final folderPath = resolve(folder);
    final sourceDirs = _sourceDirsUnder(folderPath);
    final source = <String>[];
    final rest = <String>[];
    // Each walk stops at the limit, the source folders walked first, so
    // a large platform folder is walked only while room is left
    Future<void> walk(String dir, List<String> into) async {
      await for (final file in ProjectFiles.walk(dir)) {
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

  /// The project's source folders that exist strictly inside
  /// [folderPath].
  List<String> _sourceDirsUnder(String folderPath) => [
    for (final dir in ProjectPaths(root).sourceDirs)
      if (p.isWithin(folderPath, dir) && Directory(dir).existsSync()) dir,
  ];

  /// The text of the file at [path].
  ///
  /// Throws a [FormatException] when [path] is outside the project and a
  /// [FileSystemException] when the file can't be read.
  Future<String> read(String path) async => reader.read(resolve(path));

  /// The lines of the project's files holding [text], whatever its case,
  /// at most [limit] of them, each once, as `path:line: text` with the
  /// path relative to [root] and the text cut to
  /// [AppMetric.aiSearchLineChars].
  ///
  /// The hand-written Dart code comes first, then the other files of the
  /// source folders, then the rest: searching fMoney for "language", the
  /// Xcode projects, a minified script, the generated localizations and
  /// the coverage report filled the 50 lines before its language menu,
  /// and gemma4, never shown the menu, changed nothing.
  Future<List<String>> search(String text, {required int limit}) async {
    final seen = <String>{};
    List<SearchResult> unseen(ProjectSearchHits hits) => [
      for (final hit in hits.results)
        if (seen.add('${hit.filePath}:${hit.lineNumber}')) hit,
    ];
    // The source folders searched first, so the search's own limit never
    // cuts their lines off for a minified script's; the rest only while
    // they leave room, as it comes last
    final lines = unseen(
      await searcher.searchFolders(ProjectPaths(root).sourceDirs, text),
    );
    if (lines.length < limit) {
      lines.addAll(unseen(await searcher.search(root, text)));
    }
    final ranks = <String, int>{
      for (final path in {for (final hit in lines) hit.filePath})
        path: (await _rankOf(path)).index,
    };
    int rank(SearchResult hit) => ranks[hit.filePath]!;
    // A stable sort, so each file's lines stay in order
    final ranked = lines.indexed.toList()
      ..sort(
        (a, b) =>
            rank(a.$2) != rank(b.$2) ? rank(a.$2) - rank(b.$2) : a.$1 - b.$1,
      );
    return [
      for (final (_, hit) in ranked.take(limit))
        '${p.relative(hit.filePath, from: root)}:${hit.lineNumber}: '
            '${hit.lineContent.trim().truncated(AppMetric.aiSearchLineChars)}',
    ];
  }

  /// Where the file at [path] comes in [search]'s lines.
  Future<_SearchRank> _rankOf(String path) async {
    if (path.endsWith(ProjectFiles.dartExtension) &&
        !ParsedSourceFile.isGeneratedLocalizations(path) &&
        !await ParsedSourceFile.readsAsGenerated(path)) {
      return _SearchRank.handWritten;
    }
    return _isInSourceFolder(p.relative(path, from: root))
        ? _SearchRank.source
        : _SearchRank.other;
  }

  /// Whether [path], relative to [root], is in one of the project's
  /// source folders.
  static bool _isInSourceFolder(String path) =>
      ProjectPaths.sourceFolders.contains(p.split(path).first);

  /// The absolute path of [path], relative to [root] or absolute inside it.
  ///
  /// Throws a [FormatException] for paths outside the project.
  String resolve(String path) {
    final resolved = p.normalize(p.join(root, path));
    if (resolved != p.normalize(root) && !p.isWithin(root, resolved)) {
      throw FormatException('$path is outside the project');
    }
    return resolved;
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
