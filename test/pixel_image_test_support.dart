import 'package:fide/widgets/pixel_raw_image.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bytes of one RGBA pixel.
const int _pixelBytes = 4;

/// The first pixel of the one image drawn, as RGBA bytes; null while none
/// is.
Future<List<int>?> firstPixel(WidgetTester tester) async {
  if (!isDrawn(tester)) return null;
  final image = tester.widget<PixelRawImage>(find.byType(PixelRawImage)).image!;
  final data = await tester.runAsync(image.toByteData);
  return data!.buffer.asUint8List(0, _pixelBytes);
}

/// Whether an image is drawn.
bool isDrawn(WidgetTester tester) =>
    find.byType(PixelRawImage).evaluate().isNotEmpty &&
    tester.widget<PixelRawImage>(find.byType(PixelRawImage)).image != null;
