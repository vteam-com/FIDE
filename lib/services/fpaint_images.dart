import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fpaint/files/import_file_format.dart';
import 'package:fpaint/fpaint.dart'
    show LayersProvider, LayersProviderDocument, extractImagePixels;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// Image files decoded with fPaint, layered ones (ORA, PSD, TIFF) with
/// their layers composited as fPaint shows them: each at its place, opacity
/// and blend mode, clipped to the one below when it is so set, the hidden
/// ones left out.
abstract final class FPaintImages {
  /// The formats fPaint alone reads, unknown to the `image` package.
  static const Set<ImportFileFormat> _unknownToImagePackage = {
    ImportFileFormat.ora,
    ImportFileFormat.heic,
  };

  /// The formats that may hold an animation, of which fPaint keeps the
  /// first frame only.
  static const Set<ImportFileFormat> _animatable = {
    ImportFileFormat.png,
    ImportFileFormat.webp,
  };

  /// Channels of an RGBA pixel.
  static const int _rgbaChannels = 4;

  /// fPaint's reader of [path]'s format, by its extension; null when it has
  /// none.
  static ImportFileFormat? _formatOf(String path) =>
      ImportFileFormat.fromExtension(fileExtensionOf(path));

  /// Whether fPaint reads the format of the image at [path].
  static bool canDecode(String path) => _formatOf(path) != null;

  /// Whether the image at [path] may be animated, by its format.
  static bool mayBeAnimated(String path) =>
      _animatable.contains(_formatOf(path));

  /// Whether fPaint reads the format of the image at [path] and the `image`
  /// package doesn't, so its pixels come from [pixelsOf].
  static bool isOnlyReaderOf(String path) =>
      _unknownToImagePackage.contains(_formatOf(path));

  /// The picture in [bytes], of the format [path] names, which the caller
  /// disposes.
  ///
  /// Throws a [FormatException] when fPaint can't read it.
  static Future<ui.Image> decode(Uint8List bytes, String path) async {
    final format = _formatOf(path);
    if (format == null) throw _unreadable(path);
    final document = LayersProvider();
    try {
      await format.read(document, bytes, p.basename(path));
      final image = await document.captureCompositeForExport();
      // The caller's from here on, no longer the document's to dispose
      document.cachedImage = null;
      return image;
    } on Exception catch (error) {
      throw _unreadable(path, error);
    } finally {
      document.dispose();
    }
  }

  /// The pixels of the picture in [bytes], of the format [path] names, as
  /// 8-bit RGBA.
  ///
  /// Throws a [FormatException] when fPaint can't read it.
  static Future<img.Image> pixelsOf(Uint8List bytes, String path) async {
    final image = await decode(bytes, path);
    try {
      final pixels = await extractImagePixels(
        image,
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (pixels == null) throw _unreadable(path);
      return img.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: pixels.buffer,
        bytesOffset: pixels.offsetInBytes,
        numChannels: _rgbaChannels,
      );
    } finally {
      image.dispose();
    }
  }

  /// Tells the image at [path] can't be read, because of [cause] if known.
  static FormatException _unreadable(String path, [Exception? cause]) =>
      FormatException(
        [
          RunStrings.notAnImageFideCan,
          p.basename(path),
          if (cause != null) '$cause',
        ].join(': '),
      );
}
