import 'package:fide/dialogs/quick_open_dialog.dart';
import 'package:fide/models/palette_entry.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  const root = '/project';
  const main = '$root/lib/main.dart';
  const cart = '$root/lib/cart/cart_screen.dart';
  const pubspec = '$root/pubspec.yaml';
  const files = [main, cart, pubspec];
  final commands = [
    PaletteCommand(label: 'Zoom In', group: 'View', keys: '⌘=', run: () {}),
    PaletteCommand(label: 'Run All Tests', group: 'Test', run: () {}),
  ];

  /// Opens the palette over [commands] and [searched] and returns a reader
  /// of the entry it resolved to; `null` until it closes, or when
  /// dismissed.
  Future<PaletteEntry? Function()> openOver(
    WidgetTester tester,
    List<String> searched,
  ) async {
    PaletteEntry? chosen;
    await pumpApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => chosen = await QuickOpenDialog.show(
            context,
            rootPath: root,
            files: searched,
            commands: commands,
          ),
          child: const Text('Go to File'),
        ),
      ),
    );
    await tester.tap(find.text('Go to File'));
    await tester.pumpAndSettle();
    return () => chosen;
  }

  /// Opens the palette over [files] and [commands] and returns a reader of
  /// the path of the file it resolved to.
  Future<String? Function()> open(WidgetTester tester) async {
    final chosen = await openOver(tester, files);
    return () => switch (chosen()) {
      PaletteFile(:final path) => path,
      _ => null,
    };
  }

  testWidgets('finds a command by a word of its name, showing where else it '
      'is and its keys', (tester) async {
    final chosen = await openOver(tester, files);

    await tester.enterText(find.byType(TextField), 'zoom');
    await tester.pumpAndSettle();
    expect(find.textContaining('Zoom In'), findsOneWidget);
    expect(find.textContaining('View'), findsOneWidget);
    expect(find.text('⌘='), findsOneWidget);
    expect(find.textContaining('Run All Tests'), findsNothing);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(chosen(), commands.first);
  });

  testWidgets('searches the commands alone without files', (tester) async {
    await openOver(tester, const []);

    expect(find.text('Search commands'), findsOneWidget);
    expect(find.textContaining('Run All Tests'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching commands'), findsOneWidget);
  });

  testWidgets('lists every file, then the commands, while the query is empty', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Search files and commands'), findsOneWidget);
    expect(find.text('main.dart'), findsOneWidget);
    expect(find.text('cart_screen.dart'), findsOneWidget);
    expect(find.text('pubspec.yaml'), findsOneWidget);
    expect(find.textContaining('Zoom In'), findsOneWidget);
  });

  testWidgets('keeps the files matching what is typed, Enter opening the '
      'best', (tester) async {
    final chosen = await open(tester);

    await tester.enterText(find.byType(TextField), 'cart');
    await tester.pumpAndSettle();
    expect(find.text('cart_screen.dart'), findsOneWidget);
    expect(find.text('main.dart'), findsNothing);
    expect(find.text('pubspec.yaml'), findsNothing);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(QuickOpenDialog), findsNothing);
    expect(chosen(), cart);
  });

  testWidgets('says when nothing matches, Enter then doing nothing', (
    tester,
  ) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching files or commands'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(QuickOpenDialog), findsOneWidget);
  });

  testWidgets('Down and Up move the selection, wrapping around, Enter '
      'opening the file selected', (tester) async {
    final chosen = await open(tester);

    // Up from the first entry selects the last
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(chosen(), cart);
  });

  testWidgets('opens the file tapped', (tester) async {
    final chosen = await open(tester);

    await tester.tap(find.text('pubspec.yaml'));
    await tester.pumpAndSettle();

    expect(find.byType(QuickOpenDialog), findsNothing);
    expect(chosen(), pubspec);
  });

  testWidgets('Escape closes it with no file', (tester) async {
    final chosen = await open(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byType(QuickOpenDialog), findsNothing);
    expect(chosen(), isNull);
  });
}
