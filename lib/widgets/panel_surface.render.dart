part of 'panel_surface.dart';

/// Paints [color] behind its child, but in the [_RenderPanelSurfaceGap]s
/// inside it: each stretch between two gaps is a box whose corners
/// beside a gap are rounded, traced in [outline] over its child.
class _RenderPanelSurface extends RenderProxyBox {
  _RenderPanelSurface(
    this._color, {
    required this._outline,
    required this._joinsAbove,
    required this._joinsBelow,
  });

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

  Color _outline;

  /// The color each piece is traced in; transparent draws nothing.
  Color get outline => _outline;

  /// Traces the pieces in [value].
  set outline(Color value) {
    if (value == _outline) return;
    _outline = value;
    markNeedsPaint();
  }

  bool _joinsAbove;

  /// Whether the outline leaves the surface's top edge open.
  bool get joinsAbove => _joinsAbove;

  /// Opens or closes the outline's top edge.
  set joinsAbove(bool value) {
    if (value == _joinsAbove) return;
    _joinsAbove = value;
    markNeedsPaint();
  }

  bool _joinsBelow;

  /// Whether the outline leaves the surface's bottom edge open.
  bool get joinsBelow => _joinsBelow;

  /// Opens or closes the outline's bottom edge.
  set joinsBelow(bool value) {
    if (value == _joinsBelow) return;
    _joinsBelow = value;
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
    final pieces = _pieces();
    final fill = Paint()..color = _color;
    final canvas = context.canvas;
    for (final piece in pieces) {
      canvas.drawRRect(piece.fill.shift(offset), fill);
    }
    super.paint(context, offset);
    if (_outline.a == 0) return;
    final stroke = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorderWidth.thin;
    for (final piece in pieces) {
      context.canvas.drawPath(piece.outline().shift(offset), stroke);
    }
  }

  /// The surface's pieces, top to bottom, split by the gaps.
  List<_SurfacePiece> _pieces() {
    final pieces = <_SurfacePiece>[];
    _SurfacePiece piece(
      double top,
      double bottom, {
      required bool afterGap,
      required bool beforeGap,
    }) => _SurfacePiece(
      Rect.fromLTRB(0, top, size.width, bottom),
      afterGap: afterGap,
      beforeGap: beforeGap,
      closedTop: afterGap || !_joinsAbove,
      closedBottom: beforeGap || !_joinsBelow,
    );
    var top = 0.0;
    var afterGap = false;
    for (final (gapTop, gapBottom) in _gapSpans()) {
      pieces.add(piece(top, gapTop, afterGap: afterGap, beforeGap: true));
      top = gapBottom;
      afterGap = true;
    }
    pieces.add(piece(top, size.height, afterGap: afterGap, beforeGap: false));
    return pieces;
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
}
