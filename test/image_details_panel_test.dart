import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/image_details.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/models/wcag_color.dart';
import 'package:fide/panels/right/image_details_panel.dart';
import 'package:fide/providers/image_providers.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/image_inspector.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const photoPath = '/project/assets/photo.png';
  const logoPath = '/project/assets/logo.svg';
  const width = 640;
  const height = 480;
  const fileBytes = 2048;
  const frames = 3;
  const bitsPerChannel = 8;
  const quarter = 0.25;
  const half = 0.5;
  const red = 0xFFFF0000;
  final modified = DateTime(2026, 3, 4, 5, 6, 7);

  final photo = ImageDetails(
    format: 'PNG',
    fileBytes: fileBytes,
    modified: modified,
    width: width,
    height: height,
    colorMode: 'RGBA',
    bitsPerChannel: bitsPerChannel,
    frames: frames,
    transparentShare: quarter,
    dominantColors: const [(argb: red, share: half)],
    formatDetails: const {'Interlaced': 'No'},
  );
  final logo = ImageDetails(
    format: 'SVG',
    fileBytes: fileBytes,
    modified: modified,
    dominantColors: const [(argb: red, share: half)],
  );

  /// Pumps the details of the image at [path], read by [inspector];
  /// returns the panel's provider container.
  Future<ProviderContainer> pump(
    WidgetTester tester,
    _FakeImageInspector inspector, {
    String path = photoPath,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [imageInspectorProvider.overrideWithValue(inspector)],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ImageDetailsPanel(path: path)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(ImageDetailsPanel)),
    );
  }

  testWidgets('shows the loading placeholder while the image is read', (
    tester,
  ) async {
    final pending = Completer<ImageDetails>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          imageInspectorProvider.overrideWithValue(
            _FakeImageInspector((_) => pending.future),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: ImageDetailsPanel(path: photoPath)),
        ),
      ),
    );

    expect(find.byType(LoadingPlaceholder), findsOneWidget);
    expect(find.text(AppStrings.file), findsNothing);
  });

  testWidgets('shows a raster image\'s file, size, color and format facts', (
    tester,
  ) async {
    await pump(tester, _FakeImageInspector((_) async => photo));

    expect(find.text(AppStrings.file), findsOneWidget);
    expect(find.text('PNG'), findsOneWidget);
    expect(find.text(fileBytes.readableSize), findsOneWidget);
    expect(find.text(modified.toSecond), findsOneWidget);
    expect(find.text('$width × $height px'), findsOneWidget);
    expect(find.text('4:3'), findsOneWidget);
    expect(find.text(frames.localized), findsOneWidget);
    expect(find.text('RGBA'), findsOneWidget);
    expect(find.text('$bitsPerChannel bits per channel'), findsOneWidget);
    expect(find.text('25% of pixels'), findsOneWidget);
    expect(find.text('Dominant colors'), findsOneWidget);
    expect(find.text(WcagColor(red).opaque.hex), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('PNG details'), findsOneWidget);
    expect(find.text('Interlaced'), findsOneWidget);
  });

  testWidgets('tells whether a raster image has an alpha channel', (
    tester,
  ) async {
    await pump(
      tester,
      _FakeImageInspector(
        (_) async => ImageDetails(
          format: 'JPEG',
          fileBytes: fileBytes,
          modified: modified,
          colorMode: 'RGB',
        ),
      ),
    );
    expect(find.text('None (no alpha channel)'), findsOneWidget);

    await pump(
      tester,
      _FakeImageInspector(
        (_) async => ImageDetails(
          format: 'PNG',
          fileBytes: fileBytes,
          modified: modified,
          colorMode: 'RGBA',
          transparentShare: 0,
        ),
      ),
      path: '/project/assets/opaque.png',
    );
    expect(find.text('Alpha channel, every pixel opaque'), findsOneWidget);
  });

  testWidgets('shows a vector image\'s colors by use, leaving out the '
      'sections it has nothing for', (tester) async {
    await pump(tester, _FakeImageInspector((_) async => logo), path: logoPath);

    expect(find.text('SVG'), findsOneWidget);
    expect(find.text(AppStrings.colorsUsed), findsOneWidget);
    expect(find.text('50% of uses'), findsOneWidget);
    expect(find.text(AppStrings.color), findsNothing);
    expect(find.text('Image'), findsNothing);
    expect(find.text('SVG details'), findsNothing);
  });

  testWidgets('says why when the image can\'t be read', (tester) async {
    await pump(
      tester,
      _FakeImageInspector(
        (_) => Future.error(const FormatException('Not an image')),
      ),
    );

    expect(find.textContaining('Failed to read the image'), findsOneWidget);
  });

  testWidgets('reads the image again once a save changed it on disk', (
    tester,
  ) async {
    var details = photo;
    var isCurrent = true;
    final inspector = _FakeImageInspector(
      (_) async => details,
      isCurrent: (_) => isCurrent,
    );
    final container = await pump(tester, inspector);
    expect(inspector.reads, 1);

    // A save elsewhere leaving the image as it was reads nothing
    container.read(savedFilesRevisionProvider.notifier).bump();
    await tester.pumpAndSettle();
    expect(inspector.reads, 1);

    details = logo;
    isCurrent = false;
    container.read(savedFilesRevisionProvider.notifier).bump();
    await tester.pumpAndSettle();
    expect(inspector.reads, 2);
    expect(find.text('SVG'), findsOneWidget);
    expect(find.text('PNG'), findsNothing);
  });

  testWidgets('reads the new image when shown another file', (tester) async {
    final inspector = _FakeImageInspector(
      (path) async => path == logoPath ? logo : photo,
    );
    await pump(tester, inspector);
    expect(find.text('PNG'), findsOneWidget);

    await pump(tester, inspector, path: logoPath);
    expect(inspector.reads, 2);
    expect(find.text('SVG'), findsOneWidget);
  });
}

/// An [ImageInspector] answering [_inspect] for each image, and whether
/// details read are still current with [_isCurrent], counting its reads.
class _FakeImageInspector extends ImageInspector {
  /// Creates an inspector reading images with [_inspect].
  _FakeImageInspector(this._inspect, {bool Function(String path)? isCurrent})
    : _isCurrent = isCurrent ?? ((_) => true);

  final Future<ImageDetails> Function(String path) _inspect;

  final bool Function(String path) _isCurrent;

  /// How many times an image was read.
  int reads = 0;

  @override
  Future<ImageDetails> inspect(String path) {
    reads++;
    return _inspect(path);
  }

  @override
  Future<bool> isCurrent(String path, ImageDetails details) async =>
      _isCurrent(path);
}
