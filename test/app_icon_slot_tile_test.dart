import 'package:fide/models/app_icon_review.dart';
import 'package:fide/widget_services/app_icon_slot_tile.dart';
import 'package:fide/widget_services/ico_frame_image.dart';
import 'package:fide/widgets/app_icon_image.dart';
import 'package:fide/widgets/hover_fill.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const iconPath = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/40.png';
  const absolutePath = '/project/$iconPath';
  const slotSize = 40;
  const fileSize = 1024;
  const emptyGlyph = Icons.add_photo_alternate_outlined;

  /// Pumps the tile of [slot], tapped with [onTap] and double tapped with
  /// [onDoubleTap].
  Future<void> pump(
    WidgetTester tester,
    AppIconSlotInfo slot, {
    bool isSelected = false,
    VoidCallback? onTap,
    VoidCallback? onDoubleTap,
  }) => tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppIconSlotTile(
              slot: slot,
              isSelected: isSelected,
              onTap: onTap,
              onDoubleTap: onDoubleTap,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('an empty slot shows the empty glyph, its size and a warning '
      'saying it has no file', (tester) async {
    await pump(
      tester,
      const AppIconSlotInfo(group: 'iPhone', label: '20pt @2x', size: slotSize),
    );

    expect(find.text('20pt @2x'), findsOneWidget);
    expect(find.text('$slotSize×$slotSize px'), findsOneWidget);
    expect(find.byIcon(emptyGlyph), findsOneWidget);
    expect(find.byType(StatusIndicator), findsOneWidget);
    expect(find.byTooltip('No file assigned\nEmpty'), findsOneWidget);
  });

  testWidgets('a filled slot draws its file, with no warning when nothing '
      'is wrong', (tester) async {
    await pump(
      tester,
      const AppIconSlotInfo(
        group: 'iPhone',
        label: '20pt @2x',
        filePath: iconPath,
        path: absolutePath,
        size: slotSize,
        fileWidth: slotSize,
        fileHeight: slotSize,
        isFilled: true,
      ),
    );

    final image = tester.widget<AppIconImage>(find.byType(AppIconImage));
    expect(image.path, absolutePath);
    expect(find.byType(StatusIndicator), findsNothing);
    expect(find.byTooltip(iconPath), findsOneWidget);
  });

  testWidgets('a slot of any size tells the size of its file, or that any '
      'size will do', (tester) async {
    await pump(
      tester,
      const AppIconSlotInfo(
        group: 'Launcher',
        label: 'Adaptive',
        filePath: iconPath,
        path: absolutePath,
        fileWidth: fileSize,
        fileHeight: fileSize,
        isFilled: true,
      ),
    );
    expect(find.text('$fileSize×$fileSize px'), findsOneWidget);

    await pump(
      tester,
      const AppIconSlotInfo(group: 'Launcher', label: 'Adaptive'),
    );
    expect(find.text('any size'), findsOneWidget);
  });

  testWidgets('warns of Flutter\'s default icon and each problem of the '
      'file, listed in its tooltip', (tester) async {
    await pump(
      tester,
      const AppIconSlotInfo(
        group: 'Mac',
        label: '512pt @2x',
        filePath: iconPath,
        path: absolutePath,
        size: slotSize,
        fileWidth: fileSize,
        fileHeight: fileSize,
        isFilled: true,
        isFlutterDefault: true,
        problems: ['Wrong size'],
      ),
    );

    expect(find.byType(StatusIndicator), findsOneWidget);
    expect(
      find.byTooltip("$iconPath\nFlutter's default icon\nWrong size"),
      findsOneWidget,
    );
  });

  testWidgets('draws an ICO slot from the frame of its size', (tester) async {
    await pump(
      tester,
      const AppIconSlotInfo(
        group: 'Browser',
        label: 'favicon',
        filePath: 'web/favicon.ico',
        path: '/project/web/favicon.ico',
        size: slotSize,
        fileWidth: slotSize,
        fileHeight: slotSize,
        isIco: true,
        isFilled: true,
      ),
    );

    final frame = tester.widget<IcoFrameImage>(find.byType(IcoFrameImage));
    expect(frame.size, slotSize);
    expect(find.byType(AppIconImage), findsNothing);
  });

  testWidgets('a filled slot whose file is unknown shows the empty glyph', (
    tester,
  ) async {
    await pump(
      tester,
      const AppIconSlotInfo(group: 'iPad', label: '76pt', isFilled: true),
    );

    expect(find.byIcon(emptyGlyph), findsOneWidget);
    expect(find.byType(StatusIndicator), findsNothing);
  });

  testWidgets('a tap picks the slot, a double tap opens it, and the slot '
      'picked is filled', (tester) async {
    var taps = 0;
    var doubleTaps = 0;
    await pump(
      tester,
      const AppIconSlotInfo(group: 'iPad', label: '76pt'),
      isSelected: true,
      onTap: () => taps++,
      onDoubleTap: () => doubleTaps++,
    );
    expect(tester.widget<HoverFill>(find.byType(HoverFill)).selected, isTrue);

    await tester.tap(find.text('76pt'));
    // A tap waits to tell itself from a double tap
    await tester.pump(kDoubleTapTimeout);
    expect(taps, 1);

    await tester.tap(find.text('76pt'));
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(find.text('76pt'));
    await tester.pumpAndSettle();
    expect(doubleTaps, 1);
  });
}
