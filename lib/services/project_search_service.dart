import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/editor_search.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/models/project_replacement.dart';
import 'package:fide/models/project_search_hits.dart';
import 'package:fide/models/search_options.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/search_result_node.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/tree_order.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Searches the files of a folder tree for text, line by line.
class ProjectSearchService {
  /// Creates a search service reading the files Replace All changes with
  /// [_reader].
  const ProjectSearchService({required this._reader});

  /// Reads the files [replaceAll] changes.
  final FileContentReader _reader;

  /// Searches each of [directories] in turn, as [search] does, merging the
  /// hits: at most [limit] of them shown, the rest only counted.
  Future<ProjectSearchHits> searchFolders(
    List<String> directories,
    String query, {
    SearchOptions options = SearchOptions.none,
    int limit = AppMetric.projectSearchMaxResults,
  }) async {
    final results = <SearchResult>[];
    final files = <String>[];
    var total = 0;
    for (final directory in directories) {
      final hits = await search(
        directory,
        query,
        options: options,
        limit: limit - results.length,
      );
      results.addAll(hits.results);
      files.addAll(hits.files);
      total += hits.total;
    }
    return ProjectSearchHits(results: results, files: files, total: total);
  }

  /// The matches of [query] in the files under [directoryPath], as
  /// [options] match it, in no particular file order: the first [limit]
  /// of them as results, every file holding one and their count.
  /// Unreadable files, the files under the folders of [skipping] (searched
  /// already), and the tool output and hidden folders [ProjectFiles]
  /// leaves out, are skipped.
  ///
  /// The files are read and scanned on a background isolate, so a large
  /// project doesn't freeze the window.
  Future<ProjectSearchHits> search(
    String directoryPath,
    String query, {
    SearchOptions options = SearchOptions.none,
    int limit = AppMetric.projectSearchMaxResults,
    List<String> skipping = const [],
  }) async {
    if (query.isEmpty) return ProjectSearchHits.none;
    return Isolate.run(
      () => _scan(directoryPath, query, options, limit, skipping),
    );
  }

  /// Runs [search] on the calling isolate.
  static Future<ProjectSearchHits> _scan(
    String directoryPath,
    String query,
    SearchOptions options,
    int limit,
    List<String> skipping,
  ) async {
    if (!await Directory(directoryPath).exists()) {
      return ProjectSearchHits.none;
    }

    final results = <SearchResult>[];
    final files = <String>[];
    var total = 0;
    // A file without the query anywhere is passed over whole, never split
    // into lines, as most files of a search hold no match
    final needle = options.matchCase ? query : query.toLowerCase();
    await for (final entity in const ProjectFileWalker().walk(directoryPath)) {
      if (skipping.any((folder) => p.isWithin(folder, entity.path))) continue;
      final String content;
      try {
        content = await entity.readAsString();
      } on FileSystemException {
        continue;
      }
      if (!(options.matchCase ? content : content.toLowerCase()).contains(
        needle,
      )) {
        continue;
      }
      final totalBefore = total;
      final lines = content.split('\n');
      for (var i = 0; i < lines.length; i++) {
        for (final start in EditorSearch.findMatches(
          lines[i],
          query,
          options: options,
        )) {
          total++;
          // Past the limit the matches are only counted
          if (results.length >= limit) continue;
          results.add(
            SearchResult(
              location: SourceLocation(entity.path, i + 1),
              lineContent: lines[i],
              matchStart: start,
              matchEnd: start + query.length,
            ),
          );
        }
      }
      if (total > totalBefore) files.add(entity.path);
    }
    return ProjectSearchHits(results: results, files: files, total: total);
  }

  /// The new content of each of [filePaths] with every match of [query],
  /// as [options] match it, replaced by [replacement], and how many were
  /// replaced; files without
  /// a match are left out. [contents] overrides the text on disk, such as
  /// unsaved editor edits; unreadable files, and those too big to edit,
  /// are skipped.
  Future<ProjectReplacement> replaceAll(
    Iterable<String> filePaths,
    String query,
    String replacement, {
    SearchOptions options = SearchOptions.none,
    Map<String, String> contents = const {},
  }) async {
    final files = <String, String>{};
    var count = 0;
    for (final filePath in filePaths) {
      final String? content;
      try {
        content = contents[filePath] ?? await _reader.tryRead(filePath);
      } on FileSystemException {
        continue;
      }
      if (content == null) continue;
      final replaced = EditorSearch.replaceAll(
        content,
        query,
        replacement,
        options: options,
      );
      if (replaced.count == 0) continue;
      files[filePath] = replaced.text;
      count += replaced.count;
    }
    return ProjectReplacement(files: files, count: count);
  }

  /// Groups [results] into a folder tree rooted at [rootPath], in tree
  /// order; null when there are no results.
  SearchResultNode? toTree(List<SearchResult> results, String rootPath) {
    if (results.isEmpty) return null;

    final byFile = <String, List<SearchResult>>{};
    for (final result in results) {
      byFile.putIfAbsent(result.location.path, () => []).add(result);
    }

    final root = SearchResultNode.directory(p.basename(rootPath), rootPath);
    final folders = {rootPath: root};
    for (final MapEntry(key: filePath, value: matches) in byFile.entries) {
      final parts = p.split(p.relative(filePath, from: rootPath));
      var folder = root;
      for (final part in parts.take(parts.length - 1)) {
        final partPath = p.join(folder.path, part);
        folder = folders.putIfAbsent(partPath, () {
          final child = SearchResultNode.directory(part, partPath);
          folder.children.add(child);
          return child;
        });
      }
      folder.children.add(SearchResultNode.file(parts.last, filePath, matches));
    }
    _sort(root);
    return root;
  }

  /// Sorts folder [node]'s subtree into tree order.
  static void _sort(SearchResultNode node) {
    if (!node.isDirectory) return;
    node.children.sort(
      (a, b) => TreeOrder.compare(a.isDirectory, a.name, b.isDirectory, b.name),
    );
    node.children.forEach(_sort);
  }
}
