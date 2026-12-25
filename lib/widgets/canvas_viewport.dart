import 'dart:async';
import 'dart:math' as math;

import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/canvas_controller.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Zoom and pan of a graph drawn on a [CanvasViewer], gliding from one to
/// the next: fitting the graph to the view or to its width, revealing a
/// part of it, and zooming around the middle of the view; one behavior
/// for the Architecture view, the Explorer's Layers and the Package
/// Dependencies view alike.
class CanvasViewport {
  /// Creates the viewport, its glides ticked by [vsync].
  CanvasViewport({required TickerProvider vsync})
    : _glide = AnimationController.unbounded(vsync: vsync) {
    _glide.addListener(_onGlide);
  }

  /// The spring a glide follows: Material 3 Expressive's standard spatial
  /// spring, settling with no visible bounce.
  static const SpringDescription _glideSpring = Springs.standardDefaultSpatial;

  /// Largest zoom.
  static const double maxScale = 3;

  /// Smallest zoom, showing a large graph whole.
  static const double minScale = 0.05;

  /// Glides the view from one zoom and pan to another, from 0 to 1 along
  /// [_glideSpring]; unbounded, as a spring may pass its end a little.
  final AnimationController _glide;

  /// The zoom and pan [_glide] moves through; null before the first glide.
  Animation<Matrix4>? _glideAnimation;

  /// Zoom and pan of the graph, for the canvas to follow.
  final CanvasController transformation = CanvasController();

  /// What the view was last framed for ([frameOnce]); null before.
  Object? _framedFor;

  /// Whether [dispose] ran, so a frame waiting for its moment does
  /// nothing.
  bool _isDisposed = false;

  /// Size of the graph's view in the last layout.
  Size get size => transformation.viewSize;

  /// Sets the size of the graph's view, from the canvas's layout.
  set size(Size size) => transformation.viewSize = size;

  /// The zoom showing [content] whole in [view], never past actual size;
  /// an infinite [view] side leaves that side out of the fit.
  static double fitScale(Size content, Size view) => math
      .min(view.width / content.width, view.height / content.height)
      .clamp(minScale, AppZoom.actualSize);

  /// Releases the glide and the zoom and pan.
  void dispose() {
    _isDisposed = true;
    _glide.dispose();
    transformation.dispose();
  }

  /// Frames the view once for each [key] (a project, a graph, an open
  /// file…), not after each layout for the same one: [frame] runs after
  /// the frame, once the view knows its size, given the key framed for
  /// before, null the first time or when of another type.
  void frameOnce<K extends Object>(K key, void Function(K? previous) frame) {
    final previous = _framedFor;
    if (previous == key) return;
    _framedFor = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) frame(previous is K ? previous : null);
    });
  }

  /// Glides to a graph of [content] size whole, centered, at most at
  /// actual size.
  void fit(Size content) {
    if (size.isEmpty || content.isEmpty) return;
    final scale = fitScale(content, size);
    // Centered, or from the top left when larger than the view
    final fitted = Alignment.center.inscribe(
      content * scale,
      Offset.zero & size,
    );
    _glideTo(Offset(math.max(0, fitted.left), math.max(0, fitted.top)), scale);
  }

  /// Glides to a graph of [content] size as wide as the view, from its
  /// top left corner, at most at actual size: for a graph running long
  /// downwards, or a view narrower than it is tall.
  void fitWidth(Size content) {
    if (size.isEmpty || content.isEmpty) return;
    _glideTo(Offset.zero, fitScale(content, Size(size.width, double.infinity)));
  }

  /// Glides to [part] of the graph, centered, at least at actual size;
  /// nothing when null.
  void reveal(Rect? part) {
    if (part == null) return;
    final scale = math.max(
      transformation.value.getMaxScaleOnAxis(),
      AppZoom.actualSize,
    );
    _glideTo(size.center(Offset.zero) - part.center * scale, scale);
  }

  /// Stops the running glide, as the user zooms or pans.
  void stop() => _glide.stop();

  /// Zooms by [factor] around the middle of the view.
  void zoomBy(double factor) => _glideToMatrix(
    transformation.zoomedBy(factor, minScale: minScale, maxScale: maxScale),
  );

  /// Glides to [scale], the graph's top left corner at [offset] in the
  /// view.
  void _glideTo(Offset offset, double scale) =>
      _glideToMatrix(CanvasController.placed(offset, scale));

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
