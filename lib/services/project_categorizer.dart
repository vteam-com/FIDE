import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/declared_class.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/file_stamp.dart';
import 'package:fide/models/grouping.dart';
import 'package:fide/models/project_categories.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/asset_categorizer.dart';
import 'package:fide/services/creation_visitor.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/project_tree_reader.dart';
import 'package:fide/services/widget_creation.dart';
import 'package:fide/services/widget_kinds.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

part 'project_categorizer.class_counts.dart';
part 'project_categorizer.file_facts.dart';

/// Groups a project's files into [CodeCategory] sections.
///
/// Entries of each category's folders go there. Other Dart files under
/// `lib` are sorted by their parsed code: a file building an app widget
/// (`MaterialApp`) is a view, one declaring a widget, as [WidgetKinds]
/// tells from the classes of every file of `lib`, a widget. Files outside
/// views opening a dialog (`showDialog`) move to dialogs. Assets are
/// grouped apart, by [AssetCategorizer].
///
/// Each file is read at most once per run, and not again in later runs
/// while it keeps its date and size.
class ProjectCategorizer {
  static final Logger _logger = Logger('ProjectCategorizer');

  final ProjectTreeReader _reader;

  final AssetCategorizer _assets;

  /// Reads a file's content.
  final FileContentReader _contents;

  /// Reads a file's modification time and size.
  final FileEntryService _entries;

  /// The facts of the files read, by path, kept across runs.
  final Map<String, _FileFacts> _facts = {};

  /// Creates a categorizer that loads unread folders with [_reader],
  /// groups assets with [_assets], reads files with [contents] and their
  /// stamps with [entries].
  ProjectCategorizer(
    this._reader,
    this._assets, {
    required this._contents,
    required this._entries,
  });

  /// Groups the tree under [root], counting classes from fCheck's analysis
  /// [code] of the project; without it, while it runs, each Dart file
  /// counts as one class.
  Future<ProjectCategories> categorize(
    ProjectNode root, [
    fcheck.ProjectMetrics? code,
  ]) async {
    final read = <String, Future<_FileFacts?>>{};
    Future<_FileFacts?> factsOf(ProjectNode node) =>
        read.putIfAbsent(node.path, () => _factsOf(node.path));

    final nodes = {
      for (final category in CodeCategory.values) category: <ProjectNode>[],
    };
    for (final category in CodeCategory.values) {
      for (final directory in category.directories) {
        final node = root.descendantAt(directory);
        if (node == null || node.isFile) continue;
        if (node.children.isEmpty) await _reader.loadChildren(node);
        nodes[category]!.addAll(node.children);
      }
    }

    final libFiles = _libDartFiles(root);
    await _readChangedFacts([
      ...libFiles,
      ..._files(nodes.values.expand((list) => list)),
    ]);
    await _sortByContent(libFiles, nodes, factsOf);
    await _moveDialogs(nodes, factsOf);

    final classes = _ClassCounts(code);
    final counts = {
      for (final entry in nodes.entries)
        entry.key: await _countElements(
          entry.key,
          entry.value,
          classes,
          factsOf,
        ),
    };
    // Forget the files no longer in the project
    _facts.removeWhere((path, _) => !read.containsKey(path));

    final multiClassFiles = {
      for (final entry in counts.values) ...entry.multiClassFiles,
    };

    return ProjectCategories(
      nodes: {
        for (final entry in nodes.entries)
          entry.key: entry.value..sort(ProjectNode.compareInTree),
      },
      elementCounts: {
        for (final entry in counts.entries) entry.key: entry.value.elements,
      },
      publicClassCounts: {
        for (final entry in counts.entries)
          entry.key: entry.value.publicClasses,
      },
      sourceFileCounts: {
        for (final entry in nodes.entries)
          entry.key: _files(entry.value).where(_isDart).length,
      },
      multiClassFiles: multiClassFiles,
      multiClassFolders: _foldersHolding(root.path, multiClassFiles.keys),
      assets: await _assets.categorize(root),
    );
  }

  /// The Dart files of `lib` under [root].
  static List<ProjectNode> _libDartFiles(ProjectNode root) {
    final lib = root.descendantAt(ProjectPaths.libFolder);
    return lib == null || lib.isFile
        ? const <ProjectNode>[]
        : lib.files().where(_isDart).toList();
  }

  /// Adds to [nodes] the Dart files of [libFiles], those of `lib`, no
  /// category's folder holds, by their facts ([factsOf]): a file building
  /// an app is a view, one declaring a widget, among the classes of every
  /// file of `lib`, a widget.
  static Future<void> _sortByContent(
    List<ProjectNode> libFiles,
    Map<CodeCategory, List<ProjectNode>> nodes,
    Future<_FileFacts?> Function(ProjectNode node) factsOf,
  ) async {
    final categorized = {
      for (final list in nodes.values) ..._files(list).map((node) => node.path),
    };
    final kinds = WidgetKinds([
      for (final file in libFiles) ...?(await factsOf(file))?.classes,
    ]);
    for (final file in libFiles) {
      if (categorized.contains(file.path)) continue;
      final facts = await factsOf(file);
      if (facts == null) continue;
      if (facts.isApp) {
        nodes[CodeCategory.views]!.add(file);
      } else if (facts.classes.any((type) => kinds.isWidget(type.name))) {
        nodes[CodeCategory.widgets]!.add(file);
      }
    }
  }

  /// Moves the Dart files of [nodes] opening a dialog, by their facts
  /// ([factsOf]), to dialogs; a view opening a dialog stays a view: the
  /// Analyzer tab's Dialogs in Views review lists the dialogs it builds.
  static Future<void> _moveDialogs(
    Map<CodeCategory, List<ProjectNode>> nodes,
    Future<_FileFacts?> Function(ProjectNode node) factsOf,
  ) async {
    for (final category in CodeCategory.values) {
      if (category == CodeCategory.dialogs || category == CodeCategory.views) {
        continue;
      }
      final moved = <ProjectNode>{};
      for (final node in nodes[category]!.where(_isDart)) {
        if ((await factsOf(node))?.showsDialog ?? false) moved.add(node);
      }
      nodes[category]!.removeWhere(moved.contains);
      nodes[CodeCategory.dialogs]!.addAll(moved);
    }
  }

  /// Each folder under [rootPath] holding any of [filePaths], at any depth,
  /// mapped to how many of them it holds.
  static Map<String, int> _foldersHolding(
    String rootPath,
    Iterable<String> filePaths,
  ) {
    final folders = <String, int>{};
    for (final filePath in filePaths) {
      for (
        var folder = p.dirname(filePath);
        p.isWithin(rootPath, folder);
        folder = p.dirname(folder)
      ) {
        folders.tally(folder);
      }
    }
    return folders;
  }

  /// Dart files count their top-level classes, at least one each; ARB
  /// files in [category] localization count their translations.
  ///
  /// `publicClasses` counts one per Dart file that follows fCheck's one
  /// class per file rule, and the public classes of each that breaks it,
  /// which `multiClassFiles` maps to that count. ARB files are read
  /// through [factsOf].
  Future<({int elements, int publicClasses, Map<String, int> multiClassFiles})>
  _countElements(
    CodeCategory category,
    List<ProjectNode> nodes,
    _ClassCounts classes,
    Future<_FileFacts?> Function(ProjectNode node) factsOf,
  ) async {
    var elements = 0;
    var publicClasses = 0;
    final multiClassFiles = <String, int>{};
    for (final file in _files(nodes)) {
      if (_isDart(file)) {
        elements += max(_ClassCounts.minPerFile, classes.declaredIn(file.path));
        final rulePublicClasses = classes.breakingRuleIn(file.path);
        publicClasses += rulePublicClasses ?? _ClassCounts.minPerFile;
        if (rulePublicClasses != null) {
          multiClassFiles[file.path] = rulePublicClasses;
        }
      } else if (category == CodeCategory.localization &&
          fileExtensionOf(file.path) == FileExtension.arb) {
        elements += (await factsOf(file))?.arbEntries ?? 0;
      }
    }
    return (
      elements: elements,
      publicClasses: publicClasses,
      multiClassFiles: multiClassFiles,
    );
  }

  /// Every file in [nodes] and their loaded subtrees.
  static Iterable<ProjectNode> _files(Iterable<ProjectNode> nodes) =>
      nodes.expand((node) => node.files());

  static bool _isDart(ProjectNode node) =>
      !node.isDirectory && FileTypeUtils.isDartFile(node.path);

  /// Reads the facts of the Dart and ARB files of [files] not read yet,
  /// or changed since, all in one background isolate, so no file's code
  /// is parsed on the UI isolate; a file that can't be read is left to
  /// [_factsOf].
  Future<void> _readChangedFacts(Iterable<ProjectNode> files) async {
    final stamps = <String, FileStamp>{};
    final contents = <String, String>{};
    for (final file in files) {
      final path = file.path;
      if (stamps.containsKey(path) ||
          (!FileTypeUtils.isDartFile(path) &&
              fileExtensionOf(path) != FileExtension.arb)) {
        continue;
      }
      try {
        final stamp = await _entries.stamp(path);
        if (stamp == null || _facts[path]?.stamp == stamp) continue;
        contents[path] = await _contents.read(path);
        stamps[path] = stamp;
      } on FileSystemException catch (e) {
        _logger.fine('Facts of $path left unread: $e');
      }
    }
    if (contents.isEmpty) return;
    _facts.addAll(await _factsInIsolate(contents, stamps));
  }

  /// The facts of each file of [contents], by path, as [stamps] describe
  /// them, read in a background isolate.
  static Future<Map<String, _FileFacts>> _factsInIsolate(
    Map<String, String> contents,
    Map<String, FileStamp> stamps,
  ) => Isolate.run(
    () => {
      for (final MapEntry(key: path, value: content) in contents.entries)
        path: _FileFacts(path, content, stamps[path]!),
    },
  );

  /// The facts of the file at [path], read again only when it changed
  /// since the last run; null when it can't be read.
  Future<_FileFacts?> _factsOf(String path) async {
    try {
      final stamp = await _entries.stamp(path);
      if (stamp == null) return null;
      final cached = _facts[path];
      if (cached != null && cached.stamp == stamp) return cached;
      return _facts[path] = _FileFacts(path, await _contents.read(path), stamp);
    } on FileSystemException {
      return null;
    }
  }
}
