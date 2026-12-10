part of 'side_by_side_diff.dart';

/// Where each row of a diff sits down the whole diff: every row
/// [AppSize.diffRowHeight] tall while lines are clipped, a wrapped row
/// taller by one text line per extra line it wraps to.
///
/// Jumping to a change, telling which change is in view and the minimap
/// all go by it, so they agree with the rows drawn.
class _DiffGeometry {
  /// The geometry of [rowCount] rows, each one text line tall.
  _DiffGeometry.uniform(int rowCount)
    : _tops = [for (var i = 0; i <= rowCount; i++) i * AppSize.diffRowHeight];

  /// The geometry of rows as tall as [heights], in order.
  _DiffGeometry.of(List<double> heights) : _tops = _prefixSums(heights);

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
}
