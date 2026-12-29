import 'dart:io';
import 'dart:ui' as ui;

import 'package:fide/services/fpaint_images.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

part 'fpaint_image.still_codec.dart';

/// Loads an image fPaint decodes ([FPaintImages.canDecode]), layered ones
/// composited, for any widget taking an [ImageProvider]. An animated PNG or
/// WebP, of which fPaint keeps the first frame only, plays as Flutter
/// decodes it.
@immutable
class FPaintImage extends ImageProvider<FPaintImage> {
  /// Loads the image file at [path].
  const FPaintImage.file(this.path) : bytes = null;

  /// Loads the image encoded in [bytes], of the format [path] names.
  const FPaintImage.memory(Uint8List this.bytes, {required this.path});

  /// The encoded image; null when read from the file at [path].
  final Uint8List? bytes;

  /// The image file, naming its format.
  final String path;

  @override
  Future<FPaintImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    FPaintImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: key._load(decode),
    scale: 1,
    debugLabel: key.path,
  );

  /// Decodes the image: its frames with Flutter's [decode] when animated,
  /// else its picture with fPaint.
  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final encoded = bytes ?? await File(path).readAsBytes();
    if (FPaintImages.mayBeAnimated(path)) {
      final codec = await decode(
        await ui.ImmutableBuffer.fromUint8List(encoded),
      );
      if (codec.frameCount > 1) return codec;
      codec.dispose();
    }
    return _StillCodec(await FPaintImages.decode(encoded, path));
  }

  @override
  bool operator ==(Object other) =>
      other is FPaintImage && other.bytes == bytes && other.path == path;

  @override
  int get hashCode => Object.hash(bytes, path);
}
