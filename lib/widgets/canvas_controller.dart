import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// Zoom and pan of a canvas the user pinches and drags (an image, a
/// diff of images, the architecture graph), knowing the size of its view
/// so the Zoom buttons zoom around its middle, alike everywhere.
class CanvasController extends TransformationController {
  /// Creates the controller at actual size, from the top left corner.
  CanvasController();

  /// Size of the canvas's view in its last layout; set by the canvas.
  Size viewSize = Size.zero;

  /// The zoom and pan [factor] times larger, within [minScale] and
  /// [maxScale], the point in the middle of the view staying there.
  Matrix4 zoomedBy(
    double factor, {
    required double minScale,
    required double maxScale,
  }) {
    final current = value.getMaxScaleOnAxis();
    final scale = (current * factor).clamp(minScale, maxScale);
    final translation = value.getTranslation();
    final offset = Offset(translation.x, translation.y);
    final center = viewSize.center(Offset.zero);
    final moved = center - (center - offset) * (scale / current);
    return placed(moved, scale);
  }

  /// The canvas [scale] times its size, its top left corner at [offset]
  /// in the view.
  static Matrix4 placed(Offset offset, double scale) => Matrix4.identity()
    ..translateByDouble(offset.dx, offset.dy, 0, 1)
    ..scaleByDouble(scale, scale, scale, 1);

  /// Zooms in by one canvas step, within [minScale] and [maxScale].
  void zoomIn({required double minScale, required double maxScale}) => value =
      zoomedBy(AppZoom.canvasStep, minScale: minScale, maxScale: maxScale);

  /// Zooms out by one canvas step, within [minScale] and [maxScale].
  void zoomOut({required double minScale, required double maxScale}) => value =
      zoomedBy(1 / AppZoom.canvasStep, minScale: minScale, maxScale: maxScale);
}
