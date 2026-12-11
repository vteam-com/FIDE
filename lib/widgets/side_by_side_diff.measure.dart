part of 'side_by_side_diff.dart';

/// Measures a diff's text as a [Text] showing it lays it out: in [style],
/// scaled by [scaler], in [direction].
class _DiffMeasure {
  /// Creates the measure of text in [style].
  const _DiffMeasure(this.style, this.scaler, this.direction);

  /// The direction the text runs in.
  final TextDirection direction;

  /// The text scaling of the view.
  final TextScaler scaler;

  /// The style the rows show the code in.
  final TextStyle style;

  /// The size of [content], wrapped at [maxWidth] when given.
  Size sizeOf(String content, {double? maxWidth}) {
    final painter = TextPainter(
      text: TextSpan(text: content, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    final size = painter.size;
    painter.dispose();
    return size;
  }
}
