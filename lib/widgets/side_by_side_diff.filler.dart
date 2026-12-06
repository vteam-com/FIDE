part of 'side_by_side_diff.dart';

/// Paints the diagonal hatching filling the side of a diff row where the
/// other version has a line and this one none, as VS Code's diff does, so
/// a deleted or added line reads at once as missing on this side.
///
/// The stripes are placed from the top of the diff, [top] being the row's
/// offset in it, so they run on unbroken across consecutive rows.
class _DiffFillerPainter extends CustomPainter {
  _DiffFillerPainter({required this.top, required Color color})
    : _stripe = Paint()
        ..color = color
        ..strokeWidth = AppBorderWidth.thin;

  /// Distance between two stripes, along the row.
  static const double _spacing = AppSpacing.medium;

  /// Offset of the row's top from the top of the diff.
  final double top;

  /// Pen of the stripes, made once for every repaint.
  final Paint _stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    // Each stripe rises one row height over one row height of width, so
    // its start moves left by the row's height; the phase keeps stripes
    // of consecutive rows meeting.
    final phase = top % _spacing;
    for (
      var x = -size.height - phase;
      x < size.width + size.height;
      x += _spacing
    ) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        _stripe,
      );
    }
  }

  @override
  bool shouldRepaint(_DiffFillerPainter oldDelegate) =>
      oldDelegate.top != top || oldDelegate._stripe.color != _stripe.color;
}
