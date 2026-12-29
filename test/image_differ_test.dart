import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:fide/constants/constants.dart';
import 'package:fide/services/image_differ.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'ora_test_support.dart';

/// A [width] by [height] PNG filled with [color], the pixel at (0, 0)
/// painted [corner] when given.
Uint8List _png(int width, int height, img.Color color, {img.Color? corner}) {
  final image = img.Image(width: width, height: height, numChannels: 4)
    ..clear(color);
  if (corner != null) image.setPixel(0, 0, corner);
  return img.encodePng(image);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final red = img.ColorRgba8(255, 0, 0, 255);
  final blue = img.ColorRgba8(0, 0, 255, 255);

  group('ImageDiffer', () {
    test('identical images leave the mask transparent', () {
      final result = ImageDiffer.compareSync(_png(2, 2, red), _png(2, 2, red));

      expect(result!.changedPixels, 0);
      expect(result.changedShare, 0);
      expect(result.mask.every((byte) => byte == 0), isTrue);
      expect(result.oldSize, (width: 2, height: 2));
    });

    test('a changed pixel is highlighted and counted', () {
      final result = ImageDiffer.compareSync(
        _png(2, 2, red),
        _png(2, 2, red, corner: blue),
      );

      expect(result!.changedPixels, 1);
      expect(result.changedShare, 0.25);
      final highlight = AppColor.imageDiffChanged;
      expect(result.mask.sublist(0, 4), [
        (highlight.r * 255).round(),
        (highlight.g * 255).round(),
        (highlight.b * 255).round(),
        (highlight.a * 255).round(),
      ]);
      expect(result.mask.sublist(4).every((byte) => byte == 0), isTrue);
    });

    test('pixels outside the smaller image count as changed', () {
      final result = ImageDiffer.compareSync(_png(1, 1, red), _png(2, 1, red));

      expect((result!.width, result.height), (2, 1));
      expect(result.changedPixels, 1);
      expect(result.newSize, (width: 2, height: 1));
    });

    test('undecodable bytes give no comparison', () {
      expect(
        ImageDiffer.compareSync(Uint8List.fromList([1, 2, 3]), _png(1, 1, red)),
        isNull,
      );
    });

    test('ORA files are compared by the picture their layers make', () async {
      final committed = await layeredOra();
      final modified = await layeredOra(top: const Color(0xFFFF0000));

      final same = await const ImageDiffer().compare(
        committed,
        committed,
        path: 'a.ora',
      );
      expect(same!.changedPixels, 0);
      final changed = await const ImageDiffer().compare(
        committed,
        modified,
        path: 'a.ora',
      );
      const topLayerSide = oraSide - oraTopLayerStart;
      expect(changed!.changedPixels, topLayerSide * topLayerSide);
      expect(changed.newSize, (width: oraSide, height: oraSide));
    });

    test('an ORA file fPaint fails to read gives no comparison', () async {
      expect(
        await const ImageDiffer().compare(
          await layeredOra(),
          Uint8List.fromList([1, 2, 3]),
          path: 'a.ora',
        ),
        isNull,
      );
    });
  });
}
