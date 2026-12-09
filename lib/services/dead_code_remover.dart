import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/source_writer.dart';
import 'package:path/path.dart' as p;

/// What [DeadCodeRemover.plan] found to do, by absolute path: the files
/// to delete, the new text of the files to edit, the declarations it
/// removes from them, and each dead code finding it leaves, saying why.
typedef DeadCodePlan = ({
  Set<String> deleted,
  Map<String, String> edited,
  List<String> removed,
  List<String> kept,
});

/// A range of a file's text to cut, or to replace with [text].
typedef _Cut = ({int offset, int end, String text});

/// A dead declaration to remove: the project-relative [path] of its file,
/// its [name], [where] it is for the summary, its [cut], and whether
/// another file naming it keeps it ([named]: a local variable is named in
/// its own file only).
typedef _Removal = ({
  String path,
  String name,
  String where,
  _Cut cut,
  bool named,
});

/// Removes the dead code fCheck finds, by code alone, without AI: the
/// files no entry point reaches, with the tests testing only them, and
/// the classes, functions, methods and local variables nothing uses,
/// with the imports only they used. The change is checked to compile
/// before anything is written.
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
    final edited = await _writer.checked(plan.edited, 'Removing dead code');
    for (final path in plan.deleted) {
      await File(path).delete();
    }
    await _writer.write(edited);
    return [...plan.deleted, ...edited.keys];
  }

  /// What removing [metrics]' dead code from the project at
  /// [projectPath] takes; reads the project's Dart files.
  static Future<DeadCodePlan> plan(
    String projectPath,
    fcheck.ProjectMetrics metrics,
  ) async {
    final paths = ProjectPaths(projectPath);
    final contents = <String, String>{};
    for (final folder in paths.sourceDirs) {
      if (!Directory(folder).existsSync()) continue;
      await for (final file in const ProjectFileWalker().walk(
        folder,
        extension: ProjectFiles.dartExtension,
      )) {
        contents[paths.relativeOf(file.path)] = await file.readAsString();
      }
    }
    String relative(String path) => paths.relativeOf(
      p.isAbsolute(path) ? path : p.join(metrics.analysisRootPath, path),
    );
    final kept = <String>[];
    final deleted = _deletedFiles(
      contents,
      {
        for (final issue in metrics.deadCodeIssues)
          if (issue.type == fcheck.DeadCodeIssueType.deadFile)
            relative(issue.filePath),
      },
      packageName: metrics.projectName,
      kept: kept,
    );
    final byFile = <String, List<fcheck.DeadCodeIssue>>{};
    for (final issue in metrics.deadCodeIssues) {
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
    // A name used only in what goes doesn't keep it, so names are looked
    // for in the files as the removals leave them; keeping a declaration
    // keeps the names it uses, so repeat until none is kept
    var after = _after(others, removals);
    for (var changed = true; changed;) {
      changed = false;
      for (final removal in [...removals]) {
        if (!removal.named) continue;
        final user = _userOf(removal.name, removal.path, after);
        if (user == null) continue;
        removals.remove(removal);
        kept.add('${removal.where}: $user names it');
        changed = true;
      }
      if (changed) after = _after(others, removals);
    }
    final edited = {
      for (final path in {for (final removal in removals) removal.path})
        p.join(projectPath, path): after[path]!,
    };
    final removed = [for (final removal in removals) removal.where];
    return (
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
        kept.add('$path: $keeping imports it');
        changed = true;
      }
    }
    return deleted;
  }

  /// The removals of [issues]' declarations from the file at [path],
  /// whose text is [content]; adds to [kept] why each declaration that
  /// can't go is left.
  static List<_Removal> _removalsIn(
    String path,
    String content,
    List<fcheck.DeadCodeIssue> issues,
    List<String> kept,
  ) {
    final unit = parseDart(content).unit;
    final removals = <_Removal>[];
    for (final issue in issues) {
      final where = '$path:${issue.lineNumber ?? 1} ${issue.name}';
      final finder = _DeclarationFinder(issue, unit);
      unit.accept(finder);
      final node = finder.found;
      if (node == null) {
        kept.add('$where: not found');
        continue;
      }
      if (node is FormalParameter) {
        kept.add('$where: a parameter, which its callers pass');
        continue;
      }
      if (node is MethodDeclaration && _overrides(node)) {
        kept.add('$where: an override');
        continue;
      }
      final cut = _cutOf(node, content);
      if (cut == null) {
        kept.add('$where: declared with other variables');
        continue;
      }
      removals.add((
        path: path,
        name: issue.name,
        where: where,
        cut: cut,
        named: issue.type != fcheck.DeadCodeIssueType.unusedVariable,
      ));
    }
    return removals;
  }

  /// [files]' texts, by project-relative path, once [removals] are made.
  static Map<String, String> _after(
    Map<String, String> files,
    List<_Removal> removals,
  ) {
    final cutsByFile = <String, List<_Cut>>{};
    for (final removal in removals) {
      (cutsByFile[removal.path] ??= []).add(removal.cut);
    }
    return {
      ...files,
      for (final MapEntry(key: path, value: cuts) in cutsByFile.entries)
        path: TextOffsets.applyEdits(files[path]!, {
          for (final cut in _outermost(cuts))
            cut.offset: (cut.end - cut.offset, cut.text),
        }),
    };
  }

  /// The cut removing [node] from [content], its documentation and
  /// annotations included, whole lines; an unused variable's initializer
  /// stays as a statement when it may do something. Null for a variable
  /// declared with others.
  static _Cut? _cutOf(AstNode node, String content) {
    var target = node;
    var keep = '';
    if (node is VariableDeclaration) {
      final list = node.parent;
      final statement = list?.parent;
      if (list is! VariableDeclarationList ||
          list.variables.length > 1 ||
          statement is! VariableDeclarationStatement) {
        return null;
      }
      target = statement;
      final value = node.initializer;
      if (value != null && list.lateKeyword == null && !_isInert(value)) {
        final start = TextOffsets.lineStartOf(content, statement.offset);
        final indent = content.substring(start, statement.offset);
        keep = '$indent${value.toSource()};\n';
      }
    }
    return (
      offset: TextOffsets.lineStartOf(content, target.offset),
      end: TextOffsets.lineEndAfter(content, target.end),
      text: keep,
    );
  }

  /// Whether evaluating [value] does nothing but give a value: a literal,
  /// a name, or a constant.
  static bool _isInert(Expression value) => switch (value) {
    Literal() || Identifier() || FunctionExpression() => true,
    InstanceCreationExpression(:final isConst) => isConst,
    _ => false,
  };

  /// [cuts] without those inside another, such as a dead method of a
  /// dead class.
  static List<_Cut> _outermost(List<_Cut> cuts) => [
    for (final cut in cuts)
      if (!cuts.any(
        (other) =>
            !identical(other, cut) &&
            other.offset <= cut.offset &&
            other.end >= cut.end &&
            (other.offset, other.end) != (cut.offset, cut.end),
      ))
        cut,
  ];

  /// Whether [method] overrides another, as its `@override` says.
  static bool _overrides(MethodDeclaration method) =>
      method.metadata.any((annotation) => annotation.name.name == 'override');

  /// The first file of [others] but [path] naming [name] as a word; null
  /// when none does: fCheck reports dead what only [path] names.
  static String? _userOf(String name, String path, Map<String, String> others) {
    final word = RegExp('(?<![\\w\$])${RegExp.escape(name)}(?![\\w\$])');
    return others.entries
        .where((entry) => entry.key != path && word.hasMatch(entry.value))
        .firstOrNull
        ?.key;
  }

  /// One line saying what [plan] removes, such as `Removed 2 files and 3
  /// declarations`, and what it leaves.
  static String summaryOf(DeadCodePlan plan) => [
    'Removed ${plan.deleted.length.count('file')} and '
        '${plan.removed.length.count('declaration')}',
    if (plan.kept.isNotEmpty) 'kept ${plan.kept.join('; ')}',
  ].join('; ');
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
    final line = _unit.lineInfo.getLocation(name.offset).lineNumber;
    final distance = (line - (_issue.lineNumber ?? line)).abs();
    if (_distance >= 0 && distance >= _distance) return;
    found = node;
    _distance = distance;
  }

  /// The name of the class, mixin, enum or extension declaring [method].
  static String? _ownerName(MethodDeclaration method) =>
      switch (method.parent?.parent) {
        ClassDeclaration(:final namePart) => namePart.typeName.lexeme,
        EnumDeclaration(:final namePart) => namePart.typeName.lexeme,
        MixinDeclaration(:final name) => name.lexeme,
        ExtensionDeclaration(:final name) => name?.lexeme,
        ExtensionTypeDeclaration(:final namePart) => namePart.typeName.lexeme,
        _ => null,
      };
}
