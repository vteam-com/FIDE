part of 'color_contrast_analyzer.dart';

/// Colors a fix being tried gives in place of the code's, so what it does
/// to every color of the project is judged before it is written.
class _Recoloring {
  const _Recoloring({
    this.colors = const {},
    this.added = const {},
    this.edits = const {},
  });

  /// The code's own colors.
  static const _Recoloring none = _Recoloring();

  /// The roles added to each call building a scheme, with their colors.
  final Map<AstNode, Map<String, WcagColor>> added;

  /// The color each expression changed stands for instead of its own.
  final Map<Expression, WcagColor> colors;

  /// The edit writing each change, by the expression it changes.
  final Map<Expression, SourceEdit> edits;

  /// These colors with [expression] standing for [color], as [edit]
  /// writes it.
  _Recoloring withColor(
    Expression expression,
    WcagColor color,
    SourceEdit edit,
  ) => _Recoloring(
    colors: {...colors, expression: color},
    added: added,
    edits: {...edits, expression: edit},
  );

  /// These colors with [role] given [color] beside the role whose value
  /// is [beside], as [edit] writes it.
  _Recoloring withRole(
    Expression beside,
    String role,
    WcagColor color,
    SourceEdit edit,
  ) {
    // The value's argument, the list it is in, then the call
    final call = beside.parent!.parent!.parent!;
    return _Recoloring(
      colors: colors,
      added: {
        ...added,
        call: {...?added[call], role: color},
      },
      edits: {...edits, beside: edit},
    );
  }
}
