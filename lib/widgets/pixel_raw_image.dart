import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A decoded [image] fitted inside its box, drawn with sharp pixels when
/// enlarged on screen and smoothed when shrunk: see `PixelImage`, which
/// loads it.
class PixelRawImage extends RawImage {
  /// Creates the drawing of [image], [width] by [height] when given.
  const PixelRawImage({
    super.key,
    required super.image,
    super.width,
    super.height,
    super.scale,
  }) : super(fit: BoxFit.contain);

  /// The scale at which one image pixel covers one screen pixel.
  static const double unitScale = 1;

  @override
  RenderImage createRenderObject(BuildContext context) {
    return _RenderPixelImage(
      image: image?.clone(),
      width: width,
      height: height,
      scale: scale,
      fit: fit,
      textDirection: Directionality.maybeOf(context),
    );
  }
}

/// Paints its image with the filter its on-screen scale calls for, found
/// at each paint so that zooming a canvas above it switches the filter.
class _RenderPixelImage extends RenderImage {
  _RenderPixelImage({
    super.image,
    super.width,
    super.height,
    super.scale,
    super.fit,
    super.textDirection,
  });

  @override
  void paint(PaintingContext context, Offset offset) {
    final image = this.image;
    if (image == null) return;
    final drawn = applyBoxFit(
      fit ?? BoxFit.contain,
      Size(image.width / scale, image.height / scale),
      size,
    ).destination;
    // From the box to the screen: zooms above it and the pixel ratio
    final screenScale = getTransformTo(null).getMaxScaleOnAxis();
    final enlarged =
        drawn.width * screenScale / image.width >= PixelRawImage.unitScale;
    paintImage(
      canvas: context.canvas,
      rect: offset & size,
      image: image,
      scale: scale,
      fit: fit,
      alignment: alignment.resolve(textDirection),
      filterQuality: enlarged ? FilterQuality.none : FilterQuality.medium,
    );
  }
}
