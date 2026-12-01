import 'package:fide/models/editor_search.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/unique_name.dart';

/// What the editor's caret is on, for the Info tab to help with: the name
/// there (or the text selected on one line) and the findings of its line.
class EditorCaret {
  /// Creates the caret of [filePath] on [name], starting at 1-based
  /// [line] and [column], [offset] in the text, its line's findings being
  /// [finding].
  const EditorCaret({
    required this.filePath,
    required this.line,
    required this.column,
    required this.offset,
    required this.name,
    this.finding,
  });

  /// The caret of [filePath] at 1-based [line], in [lineText] starting at
  /// [lineOffset] of the text, the caret [caretColumn] (1-based) into it:
  /// on [selected], when it is text on one line, else on the name the
  /// caret is in or just past, else on nothing ([name] empty).
  factory EditorCaret.at({
    required String filePath,
    required int line,
    required String lineText,
    required int lineOffset,
    required int caretColumn,
    required int selectionStart,
    required String selected,
    ({StatusTone tone, String message})? finding,
  }) {
    final seed = EditorSearch.seedFrom(selected);
    final index = caretColumn - 1;
    final word = seed.isNotEmpty
        ? null
        : _identifier
              .allMatches(lineText)
              .where((match) => match.start <= index && index <= match.end)
              .firstOrNull;
    final start = seed.isNotEmpty
        ? selectionStart
        : lineOffset + (word?.start ?? index);
    return EditorCaret(
      filePath: filePath,
      line: line,
      column: start - lineOffset + 1,
      offset: start,
      name: seed.isNotEmpty ? seed : word?.group(0) ?? '',
      finding: finding,
    );
  }

  /// A Dart name.
  static final RegExp _identifier = RegExp(identifierPattern);

  /// 1-based column where [name] starts.
  final int column;

  /// The file the caret is in, as an absolute path.
  final String filePath;

  /// The findings of the caret's line, most severe first, as one message
  /// with its tone; null when it has none.
  final ({StatusTone tone, String message})? finding;

  /// 1-based line of the caret.
  final int line;

  /// The name the caret is on, or the text selected; empty on neither.
  final String name;

  /// Where [name] starts in the text.
  final int offset;

  @override
  int get hashCode =>
      Object.hash(filePath, line, column, offset, name, finding);

  @override
  bool operator ==(Object other) =>
      other is EditorCaret &&
      other.filePath == filePath &&
      other.line == line &&
      other.column == column &&
      other.offset == offset &&
      other.name == name &&
      other.finding == finding;
}
