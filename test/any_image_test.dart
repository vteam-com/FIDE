import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/widgets/any_image.dart';
import 'package:fide/widgets/fpaint_image.dart';
import 'package:fide/widgets/pixel_image.dart';
import 'package:fide/widgets/pixel_raw_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'ora_test_support.dart';
import 'test_files.dart';
import 'widget_test_support.dart';

/// Pixels on each side of the flat images shown.
const int _side = 4;

/// An image of [_side] by [_side] pixels filled with [color].
img.Image _filled(img.Color color) =>
    img.Image(width: _side, height: _side, numChannels: 4)..clear(color);

void main() {
  final folder = useTempDir('fide_any_image_');
  final red = img.ColorRgba8(255, 0, 0, 255);
  final blue = img.ColorRgba8(0, 0, 255, 255);

  /// The first pixel drawn, as RGBA bytes; null while nothing is.
  Future<List<int>?> firstPixel(WidgetTester tester) async {
    final drawn = find.byType(PixelRawImage);
    if (drawn.evaluate().isEmpty) return null;
    final image = tester.widget<PixelRawImage>(drawn).image;
    if (image == null) return null;
    final data = await tester.runAsync(image.toByteData);
    return data!.buffer.asUint8List(0, 4).toList();
  }

  /// Whether an image is drawn.
  bool isDrawn(WidgetTester tester) =>
      find.byType(PixelRawImage).evaluate().isNotEmpty &&
      tester.widget<PixelRawImage>(find.byType(PixelRawImage)).image != null;

  /// What loads the image shown.
  ImageProvider providerOf(WidgetTester tester) =>
      tester.widget<PixelImage>(find.byType(PixelImage)).image;

  testWidgets('an ORA file shows its layers, and again once rewritten', (
    tester,
  ) async {
    final file = File('${folder().path}/art.ora');
    await tester.runAsync(() async {
      file.writeAsBytesSync(await layeredOra());
    });
    final container = await pumpApp(tester, AnyImage.file(file.path));
    await settle(tester, until: () => isDrawn(tester));
    expect(await firstPixel(tester), [255, 0, 0, 255]);

    await tester.runAsync(() async {
      file.writeAsBytesSync(await layeredOra(bottom: const Color(0xFF0000FF)));
    });
    await container.read(openDocumentsProvider.notifier).reloadWritten([
      file.path,
    ]);
    await settle(tester);
    expect(await firstPixel(tester), [0, 0, 255, 255]);
  });

  testWidgets('fPaint decodes what it reads, Flutter the other formats', (
    tester,
  ) async {
    final png = img.encodePng(_filled(red));
    await pumpApp(tester, AnyImage.memory(png, path: 'a.png'));
    await settle(tester, until: () => isDrawn(tester));
    expect(providerOf(tester), isA<FPaintImage>());
    expect(await firstPixel(tester), [255, 0, 0, 255]);

    final gif = img.encodeGif(_filled(blue));
    await pumpApp(tester, AnyImage.memory(gif, path: 'a.gif'));
    await settle(tester, until: () => isDrawn(tester));
    expect(providerOf(tester), isA<MemoryImage>());
    expect(await firstPixel(tester), [0, 0, 255, 255]);
  });

  testWidgets('an animated PNG still plays', (tester) async {
    final animation = _filled(red)..frameDuration = 100;
    animation.addFrame(_filled(blue)..frameDuration = 100);
    await pumpApp(
      tester,
      AnyImage.memory(img.encodePng(animation), path: 'a.png'),
    );
    await settle(tester, until: () => isDrawn(tester));
    expect(await firstPixel(tester), [255, 0, 0, 255]);

    // The next frame is decoded by the engine, then due after its duration
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(await firstPixel(tester), [0, 0, 255, 255]);
  });

  testWidgets('a file fPaint fails to read shows why nothing is drawn', (
    tester,
  ) async {
    await pumpApp(
      tester,
      AnyImage.memory(Uint8List.fromList([1, 2, 3]), path: 'broken.ora'),
    );
    final message = find.text(EditorStrings.failedToLoadImage);
    await settle(tester, until: () => message.evaluate().isNotEmpty);
    expect(message, findsOneWidget);
  });
}
