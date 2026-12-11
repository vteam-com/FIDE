part of 'side_by_side_diff.dart';

/// Where each row of a diff sits down the whole diff: every row
/// [AppSize.diffRowHeight] tall while lines are clipped, a wrapped row
/// taller by one text line per extra line it wraps to.
///
/// Jumping to a change, telling which change is in view and the minimap
/// all go by it, so they agree with the rows drawn. It measures the text
/// itself, as a [Text] showing it lays it out ([_DiffMeasure]).
class _DiffGeometry {
  /// The geometry of [rowCount] rows, each one text line tall.
  _DiffGeometry.uniform(int rowCount)
    : _tops = [for (var i = 0; i <= rowCount; i++) i * AppSize.diffRowHeight];

  /// The geometry of rows as tall as [heights], in order.
  _DiffGeometry.of(List<double> heights) : _tops = _prefixSums(heights);

  /// The geometry of [lines] wrapping at [textWidth], each row as tall as
  /// its side wrapping to the most lines, measured by [measure].
  factory _DiffGeometry.wrapped(
    List<DiffRow> lines,
    _DiffMeasure measure,
    double textWidth,
  ) {
    final fits = _fitting(measure, textWidth);
    final padding = AppPadding.listItem.vertical;
    double heightOf(String content) => content.length <= fits
        ? AppSize.diffRowHeight
        : measure.sizeOf(content, maxWidth: textWidth).height + padding;
    return _DiffGeometry.of([
      for (final line in lines)
        [
          AppSize.diffRowHeight,
          heightOf(line.oldContent),
          heightOf(line.newContent),
        ].reduce((a, b) => a > b ? a : b),
    ]);
  }

  /// How many times wider than a monospace character a glyph can be
  /// (wide East Asian characters, emoji): a line of fewer characters than
  /// half what fits can neither wrap nor be the widest.
  static const int _widestGlyphRatio = 2;

  /// Splits the rows searched in half, finding a row by its offset.
  static const int _halves = 2;

  /// The top of each row, then the bottom of the last one.
  final List<double> _tops;

  /// How many rows the diff has.
  int get rowCount => _tops.length - 1;

  /// Height of the whole diff.
  double get totalHeight => _tops.last;

  /// Height of row [index].
  double heightOf(int index) => _tops[index + 1] - _tops[index];

  /// The row at [offset] down the diff: the last one past its end.
  int rowAt(double offset) {
    var low = 0;
    var high = rowCount;
    while (low < high) {
      final middle = (low + high) ~/ _halves;
      if (_tops[middle + 1] <= offset) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  /// Offset of row [index]'s top from the top of the diff; [rowCount]
  /// gives the bottom of the last row.
  double topOf(int index) => _tops[index.clamp(0, rowCount)];

  /// The tops of rows as tall as [heights], then the bottom of the last.
  static List<double> _prefixSums(List<double> heights) {
    final tops = List<double>.filled(heights.length + 1, 0);
    for (var i = 0; i < heights.length; i++) {
      tops[i + 1] = tops[i] + heights[i];
    }
    return tops;
  }

  /// Width of the widest line on either side of [lines], unwrapped,
  /// measured by [measure]; lines too short to be the widest at any glyph
  /// width are never measured.
  static double widestLineOf(List<DiffRow> lines, _DiffMeasure measure) {
    final longest = lines.fold(
      0,
      (most, line) => [
        most,
        line.oldContent.length,
        line.newContent.length,
      ].reduce((a, b) => a > b ? a : b),
    );
    var widest = 0.0;
    for (final line in lines) {
      for (final content in [line.oldContent, line.newContent]) {
        if (content.length * _widestGlyphRatio < longest) continue;
        final width = measure.sizeOf(content).width;
        if (width > widest) widest = width;
      }
    }
    return widest;
  }

  /// How many characters always fit in [textWidth], at any glyph width:
  /// lines no longer can't wrap, so they are never measured.
  static int _fitting(_DiffMeasure measure, double textWidth) {
    final narrowest = measure.sizeOf(_sampleGlyph).width;
    return narrowest <= 0 ? 0 : textWidth ~/ (narrowest * _widestGlyphRatio);
  }

  /// The glyph a monospace character's width is measured on.
  static const String _sampleGlyph = 'M';
}
