import 'dart:async';
import 'dart:math' as math;

import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/panels/center/architecture/architecture_canvas.dart';
import 'package:fide/widgets/canvas_controller.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Zoom and pan of an [ArchitectureCanvas], gliding from one to the next:
/// fitting the graph to the view or to its width, revealing a file, and
/// zooming around the middle of the view; one behavior for the
/// Architecture view and the Explorer's Layers alike.
class ArchitectureViewport {
  /// Creates the viewport, its glides ticked by [vsync].
  ArchitectureViewport({required TickerProvider vsync})
    : _glide = AnimationController.unbounded(vsync: vsync) {
    _glide.addListener(_onGlide);
  }

  /// The spring a glide follows: Material 3 Expressive's standard spatial
  /// spring, settling with no visible bounce.
  static const SpringDescription _glideSpring = Springs.standardDefaultSpatial;

  /// Glides the view from one zoom and pan to another, from 0 to 1 along
  /// [_glideSpring]; unbounded, as a spring may pass its end a little.
  final AnimationController _glide;

  /// The zoom and pan [_glide] moves through; null before the first glide.
  Animation<Matrix4>? _glideAnimation;

  /// Zoom and pan of the graph, for the canvas to follow.
  final CanvasController transformation = CanvasController();

  /// Size of the graph's view in the last layout.
  Size get size => transformation.viewSize;

  /// Sets the size of the graph's view, from the canvas's layout.
  set size(Size size) => transformation.viewSize = size;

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
  void zoomBy(double factor) => _glideToMatrix(
    transformation.zoomedBy(
      factor,
      minScale: ArchitectureCanvas.minScale,
      maxScale: ArchitectureCanvas.maxScale,
    ),
  );

  /// Glides to [scale], the graph's top left corner at [offset] in the
  /// view.
  void _glideTo(Offset offset, double scale) => _glideToMatrix(
    Matrix4.identity()
      ..translateByDouble(offset.dx, offset.dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1),
  );

  /// Glides to the zoom and pan [end].
  void _glideToMatrix(Matrix4 end) {
    _glideAnimation = Matrix4Tween(
      begin: transformation.value,
      end: end,
    ).animate(_glide);
    _glide.value = 0;
    unawaited(_glide.animateWith(SpringSimulation(_glideSpring, 0, 1, 0)));
  }

  /// Moves the view along the running glide.
  void _onGlide() {
    if (_glideAnimation case final animation?) {
      transformation.value = animation.value;
    }
  }
}
