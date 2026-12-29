import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:fide/constants/constants.dart';
import 'package:fide/models/image_diff_result.dart';
import 'package:fide/services/fpaint_images.dart';
import 'package:image/image.dart' as img;
import 'package:logging/logging.dart';

/// Compares two raster images pixel by pixel, for an image diff's
/// Difference mode.
class ImageDiffer {
  /// Creates the differ.
  const ImageDiffer();

  static final Logger _log = Logger('ImageDiffer');

  /// Bytes per RGBA pixel.
  static const int _channels = 4;

  /// Compares the encoded [oldBytes] and [newBytes], of the format [path]
  /// names, on another isolate, or returns null when either can't be
  /// decoded, such as a vector image.
  Future<ImageDiffResult?> compare(
    Uint8List oldBytes,
    Uint8List newBytes, {
    required String path,
  }) async {
    if (!FPaintImages.isOnlyReaderOf(path)) {
      return Isolate.run(() => compareSync(oldBytes, newBytes));
    }
    final img.Image oldImage;
    final img.Image newImage;
    try {
      oldImage = await FPaintImages.pixelsOf(oldBytes, path);
      newImage = await FPaintImages.pixelsOf(newBytes, path);
    } on FormatException catch (error) {
      _log.info('No pixel comparison of $path', error);
      return null;
    }
    return Isolate.run(() => _comparePixels(oldImage, newImage));
  }

  /// Compares the encoded [oldBytes] and [newBytes] on the calling isolate;
  /// see [compare].
  static ImageDiffResult? compareSync(Uint8List oldBytes, Uint8List newBytes) {
    final oldImage = _decodeRgba(oldBytes);
    final newImage = _decodeRgba(newBytes);
    return oldImage == null || newImage == null
        ? null
        : _comparePixels(oldImage, newImage);
  }

  /// Compares [oldImage] and [newImage], both 8-bit RGBA, pixel by pixel.
  static ImageDiffResult _comparePixels(
    img.Image oldImage,
    img.Image newImage,
  ) {
    final width = oldImage.width > newImage.width
        ? oldImage.width
        : newImage.width;
    final height = oldImage.height > newImage.height
        ? oldImage.height
        : newImage.height;
    final oldPixels = oldImage.getBytes(order: img.ChannelOrder.rgba);
    final newPixels = newImage.getBytes(order: img.ChannelOrder.rgba);
    final highlight = _rgba(AppColor.imageDiffChanged);
    final mask = Uint8List(width * height * _channels);
    var changedPixels = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final inOld = x < oldImage.width && y < oldImage.height;
        final inNew = x < newImage.width && y < newImage.height;
        final changed =
            inOld != inNew ||
            (inOld &&
                !_samePixel(
                  oldPixels,
                  (y * oldImage.width + x) * _channels,
                  newPixels,
                  (y * newImage.width + x) * _channels,
                ));
        if (!changed) continue;
        changedPixels++;
        mask.setRange(
          (y * width + x) * _channels,
          (y * width + x + 1) * _channels,
          highlight,
        );
      }
    }
    return ImageDiffResult(
      mask: mask,
      width: width,
      height: height,
      changedPixels: changedPixels,
      oldSize: (width: oldImage.width, height: oldImage.height),
      newSize: (width: newImage.width, height: newImage.height),
    );
  }

  /// [bytes] decoded as 8-bit RGBA, or null when no decoder reads them.
  static img.Image? _decodeRgba(Uint8List bytes) {
    final image = img.decodeImage(bytes);
    return image?.convert(format: img.Format.uint8, numChannels: _channels);
  }

  /// The 8-bit RGBA bytes of [color].
  static List<int> _rgba(Color color) => [
    for (final channel in [color.r, color.g, color.b, color.a])
      (channel * AppMetric.colorChannelMax).round(),
  ];

  /// Whether the pixel at [a] in [aPixels] equals the one at [b] in
  /// [bPixels], all four channels alike.
  static bool _samePixel(Uint8List aPixels, int a, Uint8List bPixels, int b) {
    for (var channel = 0; channel < _channels; channel++) {
      if (aPixels[a + channel] != bPixels[b + channel]) return false;
    }
    return true;
  }
}
