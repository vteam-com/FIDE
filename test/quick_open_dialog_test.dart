import 'package:fide/dialogs/quick_open_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const root = '/project';
  const main = '$root/lib/main.dart';
  const cart = '$root/lib/cart/cart_screen.dart';
  const pubspec = '$root/pubspec.yaml';
  const files = [main, cart, pubspec];

  /// Opens the palette over [files] and returns a reader of the file it
  /// resolved to; `null` until it closes, or when dismissed.
  Future<String? Function()> open(WidgetTester tester) async {
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await QuickOpenDialog.show(
                context,
                rootPath: root,
                files: files,
              ),
              child: const Text('Go to File'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go to File'));
    await tester.pumpAndSettle();
    return () => chosen;
  }

  testWidgets('lists every file while the query is empty', (tester) async {
    await open(tester);

    expect(find.text('Search files by name'), findsOneWidget);
    expect(find.text('main.dart'), findsOneWidget);
    expect(find.text('cart_screen.dart'), findsOneWidget);
    expect(find.text('pubspec.yaml'), findsOneWidget);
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

  testWidgets('says when no file matches, Enter then doing nothing', (
    tester,
  ) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching files'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(QuickOpenDialog), findsOneWidget);
  });

  testWidgets('Down and Up move the selection, wrapping around, Enter '
      'opening the file selected', (tester) async {
    final chosen = await open(tester);

    // Up from the first file selects the last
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
