import 'dart:math' as math;

import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/panels/center/architecture/architecture_canvas.dart';
import 'package:material_ui/material_ui.dart';

/// Zoom and pan of an [ArchitectureCanvas], gliding from one to the next:
/// fitting the graph to the view or to its width, revealing a file, and
/// zooming around the middle of the view; one behavior for the
/// Architecture view and the Explorer's Layers alike.
class ArchitectureViewport {
  /// Creates the viewport, its glides ticked by [vsync].
  ArchitectureViewport({required TickerProvider vsync})
    : _glide = AnimationController(
        vsync: vsync,
        duration: AppDuration.graphPan,
      ) {
    _glide.addListener(_onGlide);
  }

  /// Glides the view from one zoom and pan to another.
  final AnimationController _glide;

  /// The zoom and pan [_glide] moves through; null before the first glide.
  Animation<Matrix4>? _glideAnimation;

  /// Size of the graph's view in the last layout.
  Size size = Size.zero;

  /// Zoom and pan of the graph, for the canvas to follow.
  final TransformationController transformation = TransformationController();

  /// Releases the glide and the zoom and pan.
  void dispose() {
    _glide.dispose();
    transformation.dispose();
  }

  /// Glides to [layout] whole, centered, at most at actual size.
  void fit(ArchitectureLayout layout) {
    final graphSize = layout.size;
    if (size.isEmpty || graphSize.isEmpty) return;
    final scale = ArchitectureCanvas.fitScale(graphSize, size);
    // Centered, or from the top left when larger than the view
    final fitted = Alignment.center.inscribe(
      graphSize * scale,
      Offset.zero & size,
    );
    _glideTo(Offset(math.max(0, fitted.left), math.max(0, fitted.top)), scale);
  }

  /// Glides to [layout] as wide as the view, from its top left corner, at
  /// most at actual size: for a view narrower than it is tall.
  void fitWidth(ArchitectureLayout layout) {
    final graphSize = layout.size;
    if (size.isEmpty || graphSize.isEmpty) return;
    _glideTo(
      Offset.zero,
      ArchitectureCanvas.fitScale(graphSize, Size(size.width, double.infinity)),
    );
  }

  /// Glides to [file] in [layout], centered, at least at actual size.
  void reveal(ArchitectureLayout layout, String file) {
    final rect = layout.nodes[file];
    if (rect == null) return;
    final scale = math.max(
      transformation.value.getMaxScaleOnAxis(),
      AppZoom.actualSize,
    );
    _glideTo(size.center(Offset.zero) - rect.center * scale, scale);
  }

  /// Stops the running glide, as the user zooms or pans.
  void stop() => _glide.stop();

  /// Zooms by [factor] around the middle of the view.
  void zoomBy(double factor) {
    final current = transformation.value.getMaxScaleOnAxis();
    final scale = (current * factor).clamp(
      ArchitectureCanvas.minScale,
      ArchitectureCanvas.maxScale,
    );
    final translation = transformation.value.getTranslation();
    final offset = Offset(translation.x, translation.y);
    // The point of the graph in the middle of the view stays there
    final center = size.center(Offset.zero);
    _glideTo(center - (center - offset) * (scale / current), scale);
  }

  /// Glides to [scale], the graph's top left corner at [offset] in the
  /// view.
  void _glideTo(Offset offset, double scale) {
    _glideAnimation = Matrix4Tween(
      begin: transformation.value,
      end: Matrix4.identity()
        ..translateByDouble(offset.dx, offset.dy, 0, 1)
        ..scaleByDouble(scale, scale, scale, 1),
    ).animate(CurvedAnimation(parent: _glide, curve: Curves.easeOut));
    _glide.forward(from: 0);
  }

  /// Moves the view along the running glide.
  void _onGlide() {
    if (_glideAnimation case final animation?) {
      transformation.value = animation.value;
    }
  }
}
