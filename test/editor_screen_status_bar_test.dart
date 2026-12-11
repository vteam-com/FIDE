import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/panels/center/editor/editor_screen_status_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the status bar of a caret at line 3, column 7, with [matchCount]
/// search matches.
Future<void> _pump(WidgetTester tester, {int matchCount = 0}) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EditorScreenStatusBar(
            showDiffView: false,
            regionsExpanded: true,
            currentLineNumber: 3,
            currentColumnNumber: 7,
            currentMatchIndex: 1,
            matchCount: matchCount,
            canFormat: true,
            fileLanguage: 'Dart',
            onToggleAllRegions: () {},
            onFormatFile: () {},
          ),
        ),
      ),
    );

void main() {
  testWidgets('the caret facts are joined as every line of facts is', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Ln 3${AppStrings.factSeparator}Col 7'), findsOneWidget);

    await _pump(tester, matchCount: 4);
    expect(
      find.text(['Ln 3', 'Col 7', '2 of 4'].join(AppStrings.factSeparator)),
      findsOneWidget,
    );
  });

  testWidgets('Format File tells its shortcut', (tester) async {
    await _pump(tester);
    expect(
      find.byTooltip(
        ShortcutHelpEntry.tooltip(
          AppStrings.formatFile,
          AppShortcut.formatFile,
        ),
      ),
      findsOneWidget,
    );
  });
}
