part of 'class_splitter.dart';

/// A text range to delete from a file.
typedef _Removal = ({int offset, int end});

/// The ranges of source text a [ClassSplitter] plan cuts, and the cutting:
/// whole declarations and lines, tidied so no blank line doubles.
class _SourceRanges {
  /// The line breaks ending a line and the blank line after it.
  static const int _blankLine = 2;

  /// [declaration]'s text with its comments, from the line after the
  /// previous declaration or directive through the end of its last line.
  static _Removal declarationRange(
    ResolvedUnitResult unit,
    CompilationUnitMember declaration,
  ) {
    final content = unit.content;
    final members = [...unit.unit.directives, ...unit.unit.declarations];
    final index = members.indexOf(declaration);
    final previous = index > 0 ? members[index - 1] : null;
    final offset = previous == null
        ? declaration.offset
        : TextOffsets.lineEndAfter(content, previous.end);
    return (
      offset: offset,
      end: TextOffsets.lineEndAfter(content, declaration.end),
    );
  }

  /// [range], whole lines of [content], with the blank line after it too
  /// when one is before it, so removing it leaves one blank line, not two.
  static _Removal tidied(String content, _Removal range) {
    final blankBefore =
        range.offset >= _blankLine &&
        content[range.offset - 1] == '\n' &&
        content[range.offset - _blankLine] == '\n';
    final blankAfter = range.end < content.length && content[range.end] == '\n';
    return blankBefore && blankAfter
        ? (offset: range.offset, end: range.end + 1)
        : range;
  }

  /// [node]'s whole line or lines, through the line break.
  static _Removal lineRange(String content, AstNode node) => (
    offset: TextOffsets.lineStartOf(content, node.offset),
    end: TextOffsets.lineEndAfter(content, node.end),
  );

  /// [content] with [removals] cut, then the directive lines
  /// [insertions] added, each placed by [withDirective].
  static String edited(
    String content,
    List<_Removal> removals,
    List<String> insertions,
  ) {
    var result = TextOffsets.applyEdits(content, {
      for (final removal in removals)
        removal.offset: (removal.end - removal.offset, ''),
    });
    for (final line in insertions) {
      result = withDirective(result, line);
    }
    return result;
  }
}
