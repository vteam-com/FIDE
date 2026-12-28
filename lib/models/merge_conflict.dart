import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';

/// Which lines of a [MergeConflict] resolving it keeps.
enum ConflictChoice {
  /// The current branch's.
  ours,

  /// Those of the branch merged into it.
  theirs,

  /// The current branch's, then the others.
  both,
}

/// A merge conflict as Git leaves it in a file: the lines of the current
/// branch ([ours]) and those of the one merged into it ([theirs]), between
/// `<<<<<<<`, `=======` and `>>>>>>>` lines.
class MergeConflict {
  const MergeConflict._({
    required this.offset,
    required this.end,
    required this.line,
    required this.ours,
    required this.theirs,
    required this.oursLabel,
    required this.theirsLabel,
  });

  /// What starts the line before the current branch's lines.
  static const String _oursMark = '<<<<<<<';

  /// What starts the line before the common ancestor's lines, which Git
  /// writes only when told to (`merge.conflictStyle`).
  static const String _baseMark = '|||||||';

  /// The line before the other branch's lines.
  static const String _theirsMark = '=======';

  /// What starts the line after the other branch's lines.
  static const String _endMark = '>>>>>>>';

  /// Offset of the conflict's first line in the text.
  final int offset;

  /// Offset just past the conflict's last line, its line break included.
  final int end;

  /// The 1-based line the conflict starts at.
  final int line;

  /// The current branch's lines, each with its line break.
  final String ours;

  /// The other branch's lines, each with its line break.
  final String theirs;

  /// What Git names the current side, such as `HEAD`.
  final String oursLabel;

  /// What Git names the other side, such as its branch.
  final String theirsLabel;

  /// The conflicts of [text], in order; one missing a mark, as when it is
  /// edited by hand, is left out.
  static List<MergeConflict> allIn(String text) {
    if (!text.contains(_oursMark)) return const [];
    final conflicts = <MergeConflict>[];
    var offset = 0;
    var line = 1;
    _OpenConflict? open;
    while (offset < text.length) {
      final end = TextOffsets.lineEndAfter(text, offset);
      final content = text
          .substring(offset, TextOffsets.lineEndOf(text, offset))
          .trimRight();
      if (_labelOf(content, _oursMark) case final label?) {
        open = _OpenConflict(offset, line, end, label);
      } else if (open != null) {
        if (_labelOf(content, _baseMark) != null) {
          open.oursEnd ??= offset;
        } else if (content == _theirsMark && open.theirsStart == null) {
          open
            ..oursEnd ??= offset
            ..theirsStart = end;
        } else if (_labelOf(content, _endMark) case final label?) {
          final theirsStart = open.theirsStart;
          if (theirsStart != null) {
            conflicts.add(
              MergeConflict._(
                offset: open.offset,
                end: end,
                line: open.line,
                ours: text.substring(open.oursStart, open.oursEnd),
                theirs: text.substring(theirsStart, offset),
                oursLabel: open.label,
                theirsLabel: label,
              ),
            );
          }
          open = null;
        }
      }
      offset = end;
      line++;
    }
    return conflicts;
  }

  /// The edit of the text resolving the conflict with [choice].
  TextEdit resolvedWith(ConflictChoice choice) =>
      TextEdit.range(offset, end, switch (choice) {
        ConflictChoice.ours => ours,
        ConflictChoice.theirs => theirs,
        ConflictChoice.both => '$ours$theirs',
      });

  /// The edit of the Dart text resolving the conflict by importing and
  /// exporting what either side does, each library once, in order; null
  /// when a side holds anything else, or both name a library otherwise
  /// (`show`, `as`), which is for the user to settle.
  TextEdit? get importsMerged {
    final oursLines = _directivesOf(ours);
    final theirsLines = _directivesOf(theirs);
    if (oursLines == null || theirsLines == null) return null;
    final merged = {...oursLines, ...theirsLines};
    if (merged.isEmpty) return null;
    for (final MapEntry(:key, :value) in theirsLines.entries) {
      if ((oursLines[key] ?? value) != value) return null;
    }
    final lines = merged.values.toList()
      ..sort((a, b) {
        // Exports follow the imports
        final byKind = (_isExport(a) ? 1 : 0) - (_isExport(b) ? 1 : 0);
        return byKind != 0 ? byKind : compareDirectiveLines(a, b);
      });
    return TextEdit.range(
      offset,
      end,
      [for (final line in lines) '$line${TextOffsets.newline}'].join(),
    );
  }

  /// Whether [line], a directive, is an export.
  static bool _isExport(String line) =>
      parseDart(line).unit.directives.firstOrNull is ExportDirective;

  /// The imports and exports [side] is made of, by kind and URI; null when
  /// it holds anything else, a comment included, or names a library twice.
  static Map<(bool, String), String>? _directivesOf(String side) {
    final parsed = parseDart(side);
    if (parsed.errors.isNotEmpty) return null;
    final directives = <(bool, String), String>{};
    var rest = side;
    for (final directive in parsed.unit.directives.reversed) {
      if (directive is! NamespaceDirective) return null;
      final uri = directive.uri.stringValue;
      if (uri == null) return null;
      final key = (directive is ExportDirective, uri);
      if (directives.containsKey(key)) return null;
      directives[key] = side.substring(directive.offset, directive.end);
      rest = rest.replaceRange(directive.offset, directive.end, '');
    }
    return rest.trim().isEmpty ? directives : null;
  }

  /// What follows [mark] on [line], a line starting with it alone or apart
  /// from its label by a space; null for any other line.
  static String? _labelOf(String line, String mark) => line == mark
      ? ''
      : line.startsWith('$mark ')
      ? line.substring(mark.length + 1)
      : null;
}

/// A conflict whose end is still to be read.
class _OpenConflict {
  /// Starts the conflict whose first line, [line], is at [offset], its
  /// lines at [oursStart], its side named [label].
  _OpenConflict(this.offset, this.line, this.oursStart, this.label);

  final int offset;
  final int line;
  final int oursStart;
  final String label;

  /// Offset past the current branch's lines, once read.
  int? oursEnd;

  /// Offset of the other branch's lines, once reached.
  int? theirsStart;
}
