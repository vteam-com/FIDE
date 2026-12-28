import 'dart:io';
import 'dart:typed_data';

import 'package:fide/providers/image_providers.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/services/image_inspector.dart';
import 'package:fide/widget_services/ico_frame_image.dart';
import 'package:fide/widgets/app_icon_image.dart';
import 'package:fide/widgets/pixel_raw_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

/// The side of the images shown, in pixels.
const int _side = 8;

/// A full color channel.
const int _full = 255;

/// A PNG filled with red, or with blue.
Uint8List _png({required bool isRed}) {
  final image = img.Image(width: _side, height: _side);
  img.fill(
    image,
    color: isRed ? img.ColorRgb8(_full, 0, 0) : img.ColorRgb8(0, 0, _full),
  );
  return img.encodePng(image);
}

/// Reads the frame [frame] holds, whatever the file.
class _FakeInspector extends ImageInspector {
  _FakeInspector(this.frame);

  Uint8List frame;

  @override
  Future<Uint8List?> icoFrame(String path, int size) async => frame;
}

void main() {
  /// The first pixel drawn, as RGBA bytes; null while nothing is.
  Future<List<int>?> firstPixel(WidgetTester tester) async {
    final drawn = find.byType(PixelRawImage);
    if (drawn.evaluate().isEmpty) return null;
    final image = tester.widget<PixelRawImage>(drawn).image;
    if (image == null) return null;
    final data = await tester.runAsync(image.toByteData);
    return data!.buffer.asUint8List(0, 4);
  }

  /// Whether an image is drawn.
  bool isDrawn(WidgetTester tester) =>
      find.byType(PixelRawImage).evaluate().isNotEmpty &&
      tester.widget<PixelRawImage>(find.byType(PixelRawImage)).image != null;

  const red = [_full, 0, 0, _full];
  const blue = [0, 0, _full, _full];

  testWidgets('an icon rewritten in place shows its new pixels', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('fide_icon');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/icon.png')
      ..writeAsBytesSync(_png(isRed: true));
    final container = await pumpApp(
      tester,
      AppIconImage(
        path: file.path,
        size: _side.toDouble(),
        fallback: const SizedBox(),
      ),
    );
    await settle(tester, until: () => isDrawn(tester));
    expect(await firstPixel(tester), red);

    file.writeAsBytesSync(_png(isRed: false));
    await container.read(openDocumentsProvider.notifier).reloadWritten([
      file.path,
    ]);
    await settle(tester);
    expect(await firstPixel(tester), blue);
  });

  testWidgets('an ICO rewritten in place shows its new frame', (tester) async {
    final inspector = _FakeInspector(_png(isRed: true));
    final container = await pumpApp(
      tester,
      IcoFrameImage(
        path: '/project/web/favicon.ico',
        size: _side,
        drawnSize: _side.toDouble(),
        fallback: const SizedBox(),
      ),
      overrides: [imageInspectorProvider.overrideWithValue(inspector)],
    );
    await settle(tester, until: () => isDrawn(tester));
    expect(await firstPixel(tester), red);

    inspector.frame = _png(isRed: false);
    await container.read(openDocumentsProvider.notifier).reloadWritten([
      '/project/web/favicon.ico',
    ]);
    await settle(tester);
    expect(await firstPixel(tester), blue);
  });
}
