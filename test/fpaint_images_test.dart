import 'dart:typed_data';

import 'package:fide/services/fpaint_images.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'ora_test_support.dart';

/// The channels of [pixel], red first.
List<num> _channels(img.Pixel pixel) => [pixel.r, pixel.g, pixel.b, pixel.a];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('knows the formats fPaint reads, and those it alone reads', () {
    for (final name in ['a.ora', 'a.PSD', 'a.tiff', 'a.png', 'a.webp']) {
      expect(FPaintImages.canDecode(name), isTrue, reason: name);
    }
    for (final name in ['a.svg', 'a.gif', 'a.bmp', 'a.ico', 'ora']) {
      expect(FPaintImages.canDecode(name), isFalse, reason: name);
    }
    expect(FPaintImages.isOnlyReaderOf('a.ora'), isTrue);
    expect(FPaintImages.isOnlyReaderOf('a.heic'), isTrue);
    expect(FPaintImages.isOnlyReaderOf('a.psd'), isFalse);
    expect(FPaintImages.mayBeAnimated('a.webp'), isTrue);
    expect(FPaintImages.mayBeAnimated('a.ora'), isFalse);
  });

  test('composites the layers of an ORA file', () async {
    final pixels = await FPaintImages.pixelsOf(await layeredOra(), 'a.ora');

    expect((pixels.width, pixels.height), (oraSide, oraSide));
    expect(_channels(pixels.getPixel(0, 0)), [255, 0, 0, 255]);
    // The blue layer where it was placed, the hidden green one left out
    expect(_channels(pixels.getPixel(oraTopLayerStart, oraTopLayerStart)), [
      0,
      0,
      255,
      255,
    ]);
  });

  test('blends a layer at its opacity', () async {
    final pixels = await FPaintImages.pixelsOf(halfOpaqueOra, 'a.ora');

    expect(_channels(pixels.getPixel(0, 0)), [255, 0, 0, 255]);
    final blended = _channels(
      pixels.getPixel(oraTopLayerStart, oraTopLayerStart),
    );
    expect(blended[0], closeTo(127, 1));
    expect(blended[1], 0);
    expect(blended[2], closeTo(127, 1));
    expect(blended[3], 255);
  });

  test('shows a clipped layer only over the one it is clipped to', () async {
    final pixels = await FPaintImages.pixelsOf(await clippedOra(), 'a.ora');

    expect(_channels(pixels.getPixel(0, 0)), [0, 0, 0, 0]);
    expect(_channels(pixels.getPixel(oraTopLayerStart, oraTopLayerStart)), [
      0,
      0,
      255,
      255,
    ]);
  });

  test('keeps every pixel of a flat image, transparency included', () async {
    final source = img.Image(width: 5, height: 3, numChannels: 4);
    for (final pixel in source) {
      final isClear = pixel.x == 0;
      pixel.setRgba(
        isClear ? 0 : pixel.x * 40,
        isClear ? 0 : pixel.y * 90,
        isClear ? 0 : 7,
        isClear ? 0 : 255,
      );
    }

    final pixels = await FPaintImages.pixelsOf(img.encodePng(source), 'a.png');

    expect(pixels.map(_channels).toList(), source.map(_channels).toList());
  });

  test('tells a file that is no image, or of no format it reads', () async {
    final junk = Uint8List.fromList([1, 2, 3]);
    for (final name in ['a.ora', 'a.psd', 'a.tiff', 'a.png', 'a.gif']) {
      await expectLater(
        FPaintImages.decode(junk, name),
        throwsFormatException,
        reason: name,
      );
    }
  });
}
