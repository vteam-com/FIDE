part of 'panel_surface.dart';

/// Paints [color] behind its child, but in the [_RenderPanelSurfaceGap]s
/// inside it: each stretch between two gaps is a box whose corners
/// beside a gap are rounded.
class _RenderPanelSurface extends RenderProxyBox {
  _RenderPanelSurface(this._color);

  /// The gaps inside the surface.
  final Set<_RenderPanelSurfaceGap> _gaps = {};

  Color _color;

  /// The surface's fill.
  Color get color => _color;

  /// Repaints the surface in [value].
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  /// Leaves [gap] clear.
  void addGap(_RenderPanelSurfaceGap gap) {
    _gaps.add(gap);
    markNeedsPaint();
  }

  /// Paints over [gap] again.
  void removeGap(_RenderPanelSurfaceGap gap) {
    _gaps.remove(gap);
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paint = Paint()..color = _color;
    final canvas = context.canvas;
    var top = 0.0;
    var afterGap = false;
    for (final (gapTop, gapBottom) in _gapSpans()) {
      canvas.drawRRect(
        _stretch(
          top,
          gapTop,
          afterGap: afterGap,
          beforeGap: true,
        ).shift(offset),
        paint,
      );
      top = gapBottom;
      afterGap = true;
    }
    canvas.drawRRect(
      _stretch(
        top,
        size.height,
        afterGap: afterGap,
        beforeGap: false,
      ).shift(offset),
      paint,
    );
    super.paint(context, offset);
  }

  /// The top and bottom of each laid out gap, in the surface's
  /// coordinates, top to bottom.
  List<(double, double)> _gapSpans() {
    final spans = [
      for (final gap in _gaps)
        if (gap.hasSize)
          MatrixUtils.transformRect(
            gap.getTransformTo(this),
            Offset.zero & gap.size,
          ),
    ]..sort((a, b) => a.top.compareTo(b.top));
    return [for (final rect in spans) (rect.top, rect.bottom)];
  }

  /// The surface from [top] to [bottom], its top corners rounded when
  /// [afterGap], its bottom ones when [beforeGap].
  RRect _stretch(
    double top,
    double bottom, {
    required bool afterGap,
    required bool beforeGap,
  }) => RRect.fromRectAndCorners(
    Rect.fromLTRB(0, top, size.width, bottom),
    topLeft: afterGap ? PanelSurface.corner : Radius.zero,
    topRight: afterGap ? PanelSurface.corner : Radius.zero,
    bottomLeft: beforeGap ? PanelSurface.corner : Radius.zero,
    bottomRight: beforeGap ? PanelSurface.corner : Radius.zero,
  );
}
