part of 'class_splitter.dart';

/// The ranges of source text a [ClassSplitter] plan cuts, and the cutting:
/// whole declarations, and the directives added.
class _SourceRanges {
  /// [declaration]'s text with its comments, from the line after the
  /// previous declaration or directive through the end of its last line.
  static TextEdit declarationRange(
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
    return TextEdit.remove(
      offset,
      TextOffsets.lineEndAfter(content, declaration.end),
    );
  }

  /// [content] with [removals] cut, then the directive lines
  /// [insertions] added, each placed by [withDirective].
  static String edited(
    String content,
    List<TextEdit> removals,
    List<String> insertions,
  ) {
    var result = TextEdit.applyAll(content, removals);
    for (final line in insertions) {
      result = withDirective(result, line);
    }
    return result;
  }
}
