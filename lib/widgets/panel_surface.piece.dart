part of 'panel_surface.dart';

/// One stretch of a [PanelSurface] between its gaps: its fill, with the
/// corners beside a gap rounded, and its outline, rounded wherever it
/// closes and left open where the surface joins another.
class _SurfacePiece {
  /// Creates the piece covering [rect].
  const _SurfacePiece(
    this.rect, {
    required this.afterGap,
    required this.beforeGap,
    required this.closedTop,
    required this.closedBottom,
  });

  /// How far the outline stays inside the piece: half its stroke, so the
  /// whole stroke falls within the piece.
  static const double _strokeInset = AppBorderWidth.thin / 2;

  /// Whether a gap is right above the piece, rounding its top corners.
  final bool afterGap;

  /// Whether a gap is right below the piece, rounding its bottom corners.
  final bool beforeGap;

  /// Whether the outline closes along the piece's bottom edge.
  final bool closedBottom;

  /// Whether the outline closes along the piece's top edge.
  final bool closedTop;

  /// The area the piece covers, in the surface's coordinates.
  final Rect rect;

  /// The piece's fill: its corners beside a gap rounded, the others square,
  /// as the island's clip rounds the outer ones.
  RRect get fill => RRect.fromRectAndCorners(
    rect,
    topLeft: afterGap ? AppRadius.island : Radius.zero,
    topRight: afterGap ? AppRadius.island : Radius.zero,
    bottomLeft: beforeGap ? AppRadius.island : Radius.zero,
    bottomRight: beforeGap ? AppRadius.island : Radius.zero,
  );

  /// The piece's outline, inside its edge so the island's clip keeps it
  /// whole: down its start side, along its bottom when [closedBottom], up
  /// its end side, along its top when [closedTop], each closed edge's
  /// corners rounded as the island's.
  Path outline() {
    final box = rect.deflate(_strokeInset);
    const radius = AppRadius.island;
    final corner = radius.x;
    final path = Path()
      ..moveTo(box.left, closedTop ? box.top + corner : box.top)
      ..lineTo(box.left, closedBottom ? box.bottom - corner : box.bottom);
    if (closedBottom) {
      path
        ..arcToPoint(
          Offset(box.left + corner, box.bottom),
          radius: radius,
          clockwise: false,
        )
        ..lineTo(box.right - corner, box.bottom)
        ..arcToPoint(
          Offset(box.right, box.bottom - corner),
          radius: radius,
          clockwise: false,
        );
    } else {
      path.moveTo(box.right, box.bottom);
    }
    path.lineTo(box.right, closedTop ? box.top + corner : box.top);
    if (closedTop) {
      path
        ..arcToPoint(
          Offset(box.right - corner, box.top),
          radius: radius,
          clockwise: false,
        )
        ..lineTo(box.left + corner, box.top)
        ..arcToPoint(
          Offset(box.left, box.top + corner),
          radius: radius,
          clockwise: false,
        );
    }
    return path;
  }
}
