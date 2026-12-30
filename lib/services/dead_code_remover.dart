import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/dead_code_plan.dart';
import 'package:fide/models/dead_code_removal.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/models/unused_code.dart';
import 'package:fide/services/dead_declaration_cut.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/source_writer.dart';
import 'package:path/path.dart' as p;

/// Removes the dead code fCheck finds, by code alone, without AI: the
/// files no entry point reaches, with the tests testing only them, and
/// the classes, functions, methods and local variables nothing uses,
/// with the imports only they used; and the dead code `dart analyze`
/// reports ([UnusedCode]): the private declarations, fields and
/// variables nothing reads, labels nothing jumps to and statements
/// nothing reaches. The change is checked to compile before anything is
/// written.
///
/// What a removal would break is left, saying why: a file another file
/// still imports, a declaration a test names, an override, a parameter
/// (its callers pass it).
class DeadCodeRemover {
  /// Creates the remover writing the files it edits through [_writer].
  const DeadCodeRemover(this._writer);

  final SourceWriter _writer;

  /// Deletes and edits the files of [plan], once its edits compile no
  /// worse than the files do now, then drops the imports the edits left
  /// unused and formats them again; returns the changed files. Throws, writing nothing, when
  /// they don't compile.
  Future<List<String>> apply(DeadCodePlan plan) async {
    final edited = await _writer.checked(
      plan.edited,
      QualityStrings.removingDeadCode,
    );
    for (final path in plan.deleted) {
      await File(path).delete();
    }
    await _writer.write(edited);
    return [...plan.deleted, ...edited.keys];
  }

  /// What removing [metrics]' dead code from the project at
  /// [projectPath] takes, with the [unused] code the analyzer reports;
  /// reads and parses the project's Dart files in a background isolate,
  /// so the UI stays responsive.
  static Future<DeadCodePlan> plan(
    String projectPath,
    fcheck.ProjectMetrics metrics, {
    UnusedCode unused = UnusedCode.none,
  }) => _planInIsolate(
    projectPath,
    metrics.deadCodeIssues,
    analysisRootPath: metrics.analysisRootPath,
    packageName: metrics.projectName,
    unused: unused,
  );

  /// What removing the [unused] code `dart analyze` reports in the project
  /// at [projectPath] takes, and nothing fCheck finds.
  static Future<DeadCodePlan> planUnused(
    String projectPath,
    UnusedCode unused,
  ) async => _planInIsolate(
    projectPath,
    const [],
    analysisRootPath: projectPath,
    packageName:
        await const ProjectConfigReader().packageName(projectPath) ?? '',
    unused: unused,
  );

  /// [_plan] run in an isolate, sent only the findings and names it reads.
  static Future<DeadCodePlan> _planInIsolate(
    String projectPath,
    List<fcheck.DeadCodeIssue> issues, {
    required String analysisRootPath,
    required String packageName,
    required UnusedCode unused,
  }) => Isolate.run(
    () => _plan(
      projectPath,
      issues,
      analysisRootPath: analysisRootPath,
      packageName: packageName,
      unused: unused,
    ),
  );

  /// What removing the dead code [issues] tell from the project at
  /// [projectPath] takes, their paths relative to [analysisRootPath],
  /// with the [unused] code the analyzer reports.
  static Future<DeadCodePlan> _plan(
    String projectPath,
    List<fcheck.DeadCodeIssue> issues, {
    required String analysisRootPath,
    required String packageName,
    required UnusedCode unused,
  }) async {
    final paths = ProjectPaths(projectPath);
    final contents = <String, String>{};
    for (final folder in paths.sourceDirs) {
      if (!Directory(folder).existsSync()) continue;
      await for (final file in const ProjectFileWalker().walk(
        folder,
        extension: FileExtension.dart,
      )) {
        contents[paths.relativeOf(file.path)] = await file.readAsString();
      }
    }
    String relative(String path) => paths.relativeOf(
      p.isAbsolute(path) ? path : p.join(analysisRootPath, path),
    );
    final kept = <String>[];
    final deleted = _deletedFiles(
      contents,
      {
        for (final issue in issues)
          if (issue.type == fcheck.DeadCodeIssueType.deadFile)
            relative(issue.filePath),
      },
      packageName: packageName,
      kept: kept,
    );
    final byFile = <String, List<fcheck.DeadCodeIssue>>{};
    for (final issue in issues) {
      final path = relative(issue.filePath);
      if (issue.type == fcheck.DeadCodeIssueType.deadFile ||
          deleted.contains(path) ||
          !contents.containsKey(path)) {
        continue;
      }
      (byFile[path] ??= []).add(issue);
    }
    final others = {
      for (final MapEntry(:key, :value) in contents.entries)
        if (!deleted.contains(key)) key: value,
    };
    final removals = [
      for (final MapEntry(key: path, value: issues) in byFile.entries)
        ..._removalsIn(path, contents[path]!, issues, kept),
    ];
    // The analyzer's too, but in a file going whole or what fCheck's
    // removals already take
    removals.addAll([
      for (final removal in unused.removals)
        if (!deleted.contains(removal.path) &&
            contents.containsKey(removal.path) &&
            !_isTaken(removal, removals))
          removal,
    ]);
    kept.addAll(unused.kept);
    // A name used only in what goes doesn't keep it, so names are looked
    // for in the files as the removals leave them; keeping a declaration
    // keeps the names it uses, so repeat until none is kept
    var after = _after(others, removals);
    final names = _FileNames(after);
    for (var changed = true; changed;) {
      changed = false;
      for (final removal in [...removals]) {
        if (!removal.named) continue;
        final user = names.userOf(removal.name, removal.path);
        if (user == null) continue;
        removals.remove(removal);
        kept.add(QualityStrings.whereUserNamesIt(removal.where, user));
        changed = true;
      }
      if (changed) {
        after = _after(others, removals);
        names.update(after);
      }
    }
    final edited = {
      for (final path in {for (final removal in removals) removal.path})
        p.join(projectPath, path): after[path]!,
    };
    final removed = [for (final removal in removals) removal.where];
    return DeadCodePlan(
      deleted: {for (final path in deleted) p.join(projectPath, path)},
      edited: edited,
      removed: removed,
      kept: kept,
    );
  }

  /// [dead] files to delete, by project-relative path, with the test files
  /// that import no other file of `lib`, leaving the files a file kept
  /// still imports; adds to [kept] why each is left.
  static Set<String> _deletedFiles(
    Map<String, String> contents,
    Set<String> dead, {
    required String packageName,
    required List<String> kept,
  }) {
    final graph = ImportGraph.parse(contents, packageName: packageName);
    final deleted = {
      for (final path in dead)
        if (contents.containsKey(path)) path,
    };
    if (deleted.isEmpty) return deleted;
    // A test of dead files alone goes with them
    for (final MapEntry(key: path, value: targets) in graph.edges.entries) {
      final libTargets = [
        for (final target in targets)
          if (p.posix.split(target).first == ProjectPaths.libFolder) target,
      ];
      if (path.endsWith(ProjectPaths.testSuffix) &&
          libTargets.isNotEmpty &&
          libTargets.every(deleted.contains)) {
        deleted.add(path);
      }
    }
    final importers = graph.importers();
    // Keeping a file keeps what it imports, so repeat until none changes
    for (var changed = true; changed;) {
      changed = false;
      for (final path in [...deleted]) {
        final keeping = importers[path]
            ?.where((importer) => !deleted.contains(importer))
            .firstOrNull;
        if (keeping == null) continue;
        deleted.remove(path);
        kept.add(QualityStrings.pathKeepingImportsIt(path, keeping));
        changed = true;
      }
    }
    return deleted;
  }

  /// The removals of [issues]' declarations from the file at [path],
  /// whose text is [content]; adds to [kept] why each declaration that
  /// can't go is left.
  static List<DeadCodeRemoval> _removalsIn(
    String path,
    String content,
    List<fcheck.DeadCodeIssue> issues,
    List<String> kept,
  ) {
    final unit = parseDart(content).unit;
    final removals = <DeadCodeRemoval>[];
    for (final issue in issues) {
      final where = DeadCodeRemoval.whereOf(
        path,
        issue.lineNumber ?? 1,
        issue.name,
      );
      final finder = _DeclarationFinder(issue, unit);
      unit.accept(finder);
      final node = finder.found;
      if (node == null) {
        kept.add(QualityStrings.whereNotFound(where));
        continue;
      }
      if (node is FormalParameter) {
        kept.add(QualityStrings.keptAsParameter(where));
        continue;
      }
      if (node is MethodDeclaration && isOverriding(node)) {
        kept.add(QualityStrings.whereAnOverride(where));
        continue;
      }
      final cut = DeadDeclarationCut.of(node, content);
      if (cut == null) {
        kept.add(QualityStrings.keptWithOtherVariables(where));
        continue;
      }
      removals.add(
        DeadCodeRemoval(
          path: path,
          name: issue.name,
          where: where,
          cuts: [cut],
          named: issue.type != fcheck.DeadCodeIssueType.unusedVariable,
        ),
      );
    }
    return removals;
  }

  /// Whether every cut of [removal] lies within one of [removals] in its
  /// file, the same code found by fCheck and the analyzer.
  static bool _isTaken(
    DeadCodeRemoval removal,
    List<DeadCodeRemoval> removals,
  ) => removal.cuts.every(
    (cut) => removals.any(
      (other) =>
          other.path == removal.path &&
          other.cuts.any(
            (taken) => taken.offset <= cut.offset && taken.end >= cut.end,
          ),
    ),
  );

  /// [files]' texts, by project-relative path, once [removals] are made.
  static Map<String, String> _after(
    Map<String, String> files,
    List<DeadCodeRemoval> removals,
  ) {
    final cutsByFile = <String, List<TextEdit>>{};
    for (final removal in removals) {
      (cutsByFile[removal.path] ??= []).addAll(removal.cuts);
    }
    return {
      ...files,
      for (final MapEntry(key: path, value: cuts) in cutsByFile.entries)
        path: TextEdit.applyAll(files[path]!, _outermost(cuts)),
    };
  }

  /// [cuts] without those inside another, such as a dead method of a
  /// dead class, and with one of those cutting the same range.
  static List<TextEdit> _outermost(List<TextEdit> cuts) => [
    for (final (index, cut) in cuts.indexed)
      if (!cuts.indexed.any(
        (other) =>
            other.$2.offset <= cut.offset &&
            other.$2.end >= cut.end &&
            ((other.$2.offset, other.$2.end) != (cut.offset, cut.end) ||
                other.$1 < index),
      ))
        cut,
  ];
}

/// The identifiers each file names, by project-relative path, read once
/// and read again only for the files a change rewrites, so looking for a
/// name's user is a set lookup per file rather than a search of its text.
class _FileNames {
  _FileNames(Map<String, String> files) {
    update(files);
  }

  /// A run of the characters an identifier is made of, as
  /// [wholeIdentifier] reads a name's bounds.
  static final RegExp _identifier = RegExp(r'[\w$]+');

  /// Each file's text, as last read.
  Map<String, String> _texts = const {};

  /// The identifiers each file names.
  final Map<String, Set<String>> _names = {};

  /// Reads again the files of [files] whose text changed.
  void update(Map<String, String> files) {
    for (final MapEntry(key: path, value: text) in files.entries) {
      if (identical(_texts[path], text)) continue;
      _names[path] = {
        for (final match in _identifier.allMatches(text)) match[0]!,
      };
    }
    _texts = files;
  }

  /// The first file but [path] naming [name] as a word; null when none
  /// does: fCheck reports dead what only [path] names.
  String? userOf(String name, String path) => _texts.keys
      .where((file) => file != path && _names[file]!.contains(name))
      .firstOrNull;
}

/// Finds the declaration a dead code finding names: the class, function,
/// method (in its owner) or local variable or parameter of its name,
/// nearest its line.
class _DeclarationFinder extends RecursiveAstVisitor<void> {
  _DeclarationFinder(this._issue, this._unit);

  final fcheck.DeadCodeIssue _issue;

  final CompilationUnit _unit;

  /// Line distance of [found] from the finding's line.
  int _distance = -1;

  /// The declaration found; null when none matches.
  AstNode? found;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (_issue.type == fcheck.DeadCodeIssueType.deadClass) {
      _consider(node, node.namePart.typeName);
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    if (_issue.type == fcheck.DeadCodeIssueType.deadClass) {
      _consider(node, node.namePart.typeName);
    }
    super.visitEnumDeclaration(node);
  }

  @override
  void visitFormalParameterList(FormalParameterList node) {
    if (_issue.type == fcheck.DeadCodeIssueType.unusedVariable) {
      for (final parameter in node.parameters) {
        if (parameter.name case final name?) _consider(parameter, name);
      }
    }
    super.visitFormalParameterList(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (_issue.type == fcheck.DeadCodeIssueType.deadFunction &&
        _issue.owner == null &&
        node.parent is CompilationUnit) {
      _consider(node, node.name);
    }
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (_issue.type == fcheck.DeadCodeIssueType.deadFunction &&
        _ownerName(node) == _issue.owner) {
      _consider(node, node.name);
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    if (_issue.type == fcheck.DeadCodeIssueType.deadClass) {
      _consider(node, node.name);
    }
    super.visitMixinDeclaration(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (_issue.type == fcheck.DeadCodeIssueType.unusedVariable &&
        node.parent?.parent is VariableDeclarationStatement) {
      _consider(node, node.name);
    }
    super.visitVariableDeclaration(node);
  }

  /// Keeps [node], declaring [name], when it is the finding's name and
  /// nearer its line than the one found so far.
  void _consider(AstNode node, Token name) {
    if (name.lexeme != _issue.name) return;
    final line = _unit.lineInfo.lineAt(name.offset);
    final distance = (line - (_issue.lineNumber ?? line)).abs();
    if (_distance >= 0 && distance >= _distance) return;
    found = node;
    _distance = distance;
  }

  /// The name of the class, mixin, enum or extension declaring [method].
  static String? _ownerName(MethodDeclaration method) =>
      switch (method.parent?.parent) {
        final CompilationUnitMember owner => nameOf(owner),
        _ => null,
      };
}
