import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/services/parsed_source_file.dart';

/// Where the Spelling check is told to look away in a Dart file, as
/// fCheck's analyzers are, by an `// ignore: fcheck_spelling` comment:
///
/// - ending a line, it skips that line;
/// - alone on its line, it skips the line after it, as fCheck's
///   hardcoded strings check reads it, the one form fitting before a
///   string written over several lines;
/// - a string starting on a skipped line is skipped to its end, so dummy
///   keys and data in a test are left alone;
/// - among the comments a file starts with, it skips the whole file.
///
/// Written as fCheck's analyzers are, so it moves into fCheck with the
/// check.
class SpellingIgnores {
  SpellingIgnores._();

  /// The analyzer's name in `// ignore:` comments, in fCheck's naming.
  static const String ignoreName = 'fcheck_spelling';

  /// The comment Ignore in Code writes.
  static const String comment = '// ignore: $ignoreName';

  /// The 1-based lines of [content], the Dart file at [path], the check
  /// skips; null when it skips the whole file.
  static Set<int>? skippedLines(String path, String content) {
    // Most files say nothing of it: no parse for them
    if (!content.contains(ignoreName)) return const {};
    final file = ParsedSourceFile(path, content, ignoreName: ignoreName);
    if (file.isIgnored) return null;
    final lines = content.split('\n');
    final skipped = {
      for (var line = 1; line <= lines.length; line++)
        if (_isSkipped(file, lines, line)) line,
    };
    if (skipped.isEmpty) return skipped;
    return {
      ...skipped,
      for (final (:start, :end) in _strings(file.unit))
        if (skipped.contains(start))
          for (var line = start; line <= end; line++) line,
    };
  }

  /// The edit making the check skip line [line] of [content], the Dart
  /// file at [path]: the comment alone on a line above it, indented as it,
  /// or above the line starting the string written over several lines
  /// that holds it, as no comment fits inside the string; null when the
  /// check skips it already.
  static TextEdit? ignoring(String path, String content, int line) {
    final file = ParsedSourceFile(path, content, ignoreName: ignoreName);
    final lines = content.split('\n');
    if (file.isIgnored || _isSkipped(file, lines, line)) return null;
    final lineInfo = file.unit.lineInfo;
    final target = _strings(file.unit)
        .where((string) => string.start < line && line <= string.end)
        .map((string) => string.start)
        .fold(line, (first, start) => start < first ? start : first);
    if (target != line && _isSkipped(file, lines, target)) return null;
    final offset = lineInfo.getOffsetOfLine(target - 1);
    final indent = TextOffsets.indentOf(
      content,
      TextOffsets.lineEndOf(content, offset),
    );
    return TextEdit(offset, 0, '$indent$comment\n');
  }

  /// [content], the Dart file at [path], with the comments making the
  /// check skip each of its 1-based [lines], one per line or string held.
  static String ignoringAll(String path, String content, Iterable<int> lines) =>
      TextEdit.applyAll(content, [
        for (final line in lines) ?ignoring(path, content, line),
      ]);

  /// Whether the check skips 1-based [line] of [file], whose [lines]
  /// they are: it ends with the comment, or the line before is the
  /// comment alone.
  static bool _isSkipped(ParsedSourceFile file, List<String> lines, int line) {
    if (file.hasIgnoreOn(line)) return true;
    final previous = line - 1;
    return previous >= 1 &&
        lines[previous - 1].trim().startsWith('//') &&
        file.hasIgnoreOn(previous);
  }

  /// The first and last lines of each string of [unit] written over
  /// several lines.
  static List<({int start, int end})> _strings(CompilationUnit unit) {
    final collector = _MultiLineStrings(unit.lineInfo);
    unit.accept(collector);
    return collector.found;
  }
}

/// Collects the strings of a unit written over several lines, by their
/// first and last lines.
class _MultiLineStrings extends RecursiveAstVisitor<void> {
  _MultiLineStrings(this._lineInfo);

  final LineInfo _lineInfo;

  /// The strings found, by their first and last lines.
  final List<({int start, int end})> found = [];

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) => _add(node);

  @override
  void visitStringInterpolation(StringInterpolation node) {
    _add(node);
    super.visitStringInterpolation(node);
  }

  /// Records [node] when it spans several lines.
  void _add(StringLiteral node) {
    final start = _lineInfo.lineAt(node.offset);
    final end = _lineInfo.lineAt(node.end);
    if (end > start) found.add((start: start, end: end));
  }
}
