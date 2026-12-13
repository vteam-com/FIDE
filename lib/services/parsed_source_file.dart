import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// A Dart file of a project, parsed without resolving it, as fCheck's
/// analyzers read code, with what the `// ignore:` comments naming an
/// analyzer ([ignoreName]) skip: the code starting on the line one ends,
/// or the whole file when it is in the comments the file starts with.
///
/// Shared by the analyses FIDE evaluates before they move into fCheck.
class ParsedSourceFile {
  /// Parses [content], the file at [path], for the analyzer skipped by
  /// `// ignore: <ignoreName>` comments.
  ParsedSourceFile(this.path, String content, {required this.ignoreName})
    : unit = parseString(
        content: content,
        path: path,
        throwIfDiagnostics: false,
      ).unit,
      _lines = content.split('\n') {
    isIgnored = _startsIgnored(_lines);
  }

  /// File name endings of generated code, which no one fixes by hand.
  static const List<String> generatedSuffixes = [
    '.g.dart',
    '.freezed.dart',
    '.gr.dart',
    '.mocks.dart',
    '.pb.dart',
  ];

  /// What the comments a generated file starts with say, in any case:
  /// `// GENERATED FILE. DO NOT EDIT.`, build_runner's `// GENERATED CODE -
  /// DO NOT MODIFY BY HAND`, Flutter's `// Generated file. Do not edit.`
  static final RegExp _generatedHeader = RegExp(
    r'\bgenerated\b[\s\S]*\bdo not (edit|modify)\b',
    caseSensitive: false,
  );

  /// A comment skipping analyzers on its line, the names after the colon.
  static final RegExp _lineIgnore = RegExp(r'//\s*ignore\s*:(.*)$');

  /// The analyzer's name in `// ignore:` comments, such as
  /// `fcheck_color_contrast`.
  final String ignoreName;

  /// Whether the file skips the analyzer altogether.
  late final bool isIgnored;

  /// Absolute path of the file.
  final String path;

  /// The parsed code.
  final CompilationUnit unit;

  final List<String> _lines;

  /// Whether [node] or a node around it starts on a line that skips the
  /// analyzer, as fCheck's ignore comments do.
  bool isIgnoredAt(AstNode node) {
    if (isIgnored) return true;
    for (AstNode? current = node; current != null; current = current.parent) {
      if (_skips(_lines[lineOf(current) - 1])) return true;
    }
    return false;
  }

  /// The 1-based line [node] starts on: for a declaration, the line of
  /// its keyword or name, after its doc comment and annotations, where an
  /// ignore comment ends and a finding points.
  int lineOf(AstNode node) => unit.lineInfo.lineAt(
    node is AnnotatedNode
        ? node.firstTokenAfterCommentAndMetadata.offset
        : node.offset,
  );

  /// Whether 1-based [line] ends with a comment skipping the analyzer, or
  /// is that comment alone.
  bool hasIgnoreOn(int line) => _skips(_lines[line - 1]);

  /// Whether [line] has a comment skipping the analyzer.
  bool _skips(String line) {
    final names = _lineIgnore.firstMatch(line)?.group(1)?.split(',');
    return names?.any((name) => name.trim() == ignoreName) ?? false;
  }

  /// Whether the comments [lines] start with skip the analyzer.
  bool _startsIgnored(List<String> lines) {
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (!trimmed.startsWith('//')) return false;
      if (_skips(trimmed)) return true;
    }
    return false;
  }

  /// Whether the file at [path] is Dart code written by hand: a Dart file
  /// whose name, folder and first comments don't say it is generated. A
  /// file that can't be read, deleted or not UTF-8, counts as hand-written.
  static bool isHandWrittenDart(String path) {
    if (!_hasHandWrittenName(path)) return false;
    try {
      return !startsAsGenerated(File(path).readAsLinesSync());
    } on FileSystemException {
      return true;
    }
  }

  /// Whether the file at [path] is Dart code written by hand, as
  /// [isHandWrittenDart] tells, read without blocking.
  static Future<bool> readsAsHandWrittenDart(String path) async {
    if (!_hasHandWrittenName(path)) return false;
    try {
      return !startsAsGenerated(await File(path).readAsLines());
    } on FileSystemException {
      return true;
    }
  }

  /// Whether [path] names a Dart file neither its name nor its folder
  /// says is generated.
  static bool _hasHandWrittenName(String path) =>
      fileExtensionOf(path) == FileExtension.dart &&
      !generatedSuffixes.any(path.endsWith) &&
      !isGeneratedLocalizations(path);

  /// The hand-written Dart files of the [folders] of the project at
  /// [projectPath], normalized and in order: generated code and the
  /// folders [ProjectFiles] skips left out, as [ProjectFileWalker] lists
  /// them; none for a missing folder.
  static List<String> handWritten(String projectPath, List<String> folders) => [
    for (final folder in folders)
      for (final path in const ProjectFileWalker().dartFilesSync(
        p.join(projectPath, folder),
      ))
        if (isHandWrittenDart(path)) path,
  ]..sort();

  /// Whether the file at [path] is localizations `flutter gen-l10n`
  /// generated, which say nothing of it in their comments.
  static bool isGeneratedLocalizations(String path) =>
      p.basename(path).startsWith('app_localizations') ||
      p.split(path).contains('generated');

  /// Whether the comments [lines] start with say the file is generated
  /// and not to be edited.
  static bool startsAsGenerated(List<String> lines) =>
      _generatedHeader.hasMatch(_leadingComments(lines).join('\n'));

  /// The comments [lines] start with, before any code.
  static Iterable<String> _leadingComments(List<String> lines) => lines
      .map((line) => line.trim())
      .takeWhile((line) => line.isEmpty || line.startsWith('//'));

  /// The hand-written Dart files under [libPath], by path, for the
  /// analyzer named [ignoreName], listed as [handWritten] lists them; none
  /// when there is no such folder.
  static List<ParsedSourceFile> readAll(
    String libPath, {
    required String ignoreName,
  }) => [
    for (final path in const ProjectFileWalker().dartFilesSync(libPath))
      if (isHandWrittenDart(path))
        ParsedSourceFile(
          path,
          File(path).readAsStringSync(),
          ignoreName: ignoreName,
        ),
  ];
}
