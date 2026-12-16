import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/ignore_comment.dart';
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

  /// What starts a script's first line naming its interpreter, which must
  /// stay first.
  static const String _shebang = '#!';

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
  static TextEdit? ignoring(String path, String content, int line) =>
      _Ignoring(path, content).at(line);

  /// [content], the Dart file at [path], with the comments making the
  /// check skip each of its 1-based [lines], one per line or string held;
  /// the file parsed once for them all.
  static String ignoringAll(String path, String content, Iterable<int> lines) {
    final ignoring = _Ignoring(path, content);
    return TextEdit.applyAll(content, [
      for (final line in lines) ?ignoring.at(line),
    ]);
  }

  /// [content], the Dart file at [path], skipped whole by the comment
  /// atop it (after a `#!` line), the comments skipping a line or a
  /// string in it dropped as moot, their other codes kept; as it is when
  /// the check skips it whole already.
  static String ignoringFile(String path, String content) {
    final file = ParsedSourceFile(path, content, ignoreName: ignoreName);
    if (file.isIgnored) return content;
    final head = content.startsWith(_shebang)
        ? TextOffsets.lineEndAfter(content, 0)
        : 0;
    return TextEdit.applyAll(content, [
      TextEdit.insert(head, '$comment\n'),
      for (final token in _comments(file.unit)) ?_dropped(content, token),
    ]);
  }

  /// The edit taking the check's code out of [comment], a comment of
  /// [content]: the line going when it was the comment alone, the comment
  /// with the space before it when it ended a line, its other codes kept;
  /// null when it doesn't name the check.
  static TextEdit? _dropped(String content, Token comment) {
    final lexeme = comment.lexeme;
    final codes = IgnoreComment.parse(lexeme)?.codes ?? const [];
    if (!codes.contains(ignoreName)) return null;
    final kept = IgnoreComment.keeping(lexeme, (code) => code != ignoreName);
    if (kept.isNotEmpty) return TextEdit(comment.offset, lexeme.length, kept);
    final lineStart = TextOffsets.lineStartOf(content, comment.offset);
    final before = content.substring(lineStart, comment.offset).trimRight();
    return before.isEmpty
        ? TextEdit.remove(
            lineStart,
            TextOffsets.lineEndAfter(content, comment.end),
          )
        : TextEdit.remove(lineStart + before.length, comment.end);
  }

  /// Every comment of [unit], in order.
  static Iterable<Token> _comments(CompilationUnit unit) sync* {
    for (Token? token = unit.beginToken; token != null; token = token.next) {
      for (Token? c = token.precedingComments; c != null; c = c.next) {
        yield c;
      }
      if (token.isEof) return;
    }
  }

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

/// A Dart file parsed once to plan the comments skipping its lines, for
/// [SpellingIgnores.ignoring] and [SpellingIgnores.ignoringAll].
class _Ignoring {
  _Ignoring(String path, this._content)
    : _file = ParsedSourceFile(
        path,
        _content,
        ignoreName: SpellingIgnores.ignoreName,
      ),
      _lines = _content.split('\n');

  /// The file's text.
  final String _content;

  /// The file, parsed.
  final ParsedSourceFile _file;

  /// The file's lines.
  final List<String> _lines;

  /// The strings of the file written over several lines, by their first
  /// and last lines.
  late final List<({int start, int end})> _strings = SpellingIgnores._strings(
    _file.unit,
  );

  /// See [SpellingIgnores.ignoring].
  TextEdit? at(int line) {
    if (_file.isIgnored || SpellingIgnores._isSkipped(_file, _lines, line)) {
      return null;
    }
    final target = _strings
        .where((string) => string.start < line && line <= string.end)
        .map((string) => string.start)
        .fold(line, (first, start) => start < first ? start : first);
    if (target != line && SpellingIgnores._isSkipped(_file, _lines, target)) {
      return null;
    }
    final offset = _file.unit.lineInfo.getOffsetOfLine(target - 1);
    final indent = TextOffsets.indentOf(
      _content,
      TextOffsets.lineEndOf(_content, offset),
    );
    return TextEdit(offset, 0, '$indent${SpellingIgnores.comment}\n');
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
