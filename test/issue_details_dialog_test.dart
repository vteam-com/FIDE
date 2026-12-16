import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/issue_details_dialog.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const issue = QualityIssue(
    label: 'Magic numbers',
    guidance: 'Name each number.',
    findings: [
      QualityFinding(
        location: SourceLocation('/project/lib/a.dart', 3),
        text: '42',
      ),
    ],
    rootPath: '/project',
  );

  Future<void> show(WidgetTester tester, QualityIssue shown) =>
      tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: IssueDetailsDialog(issue: shown, title: Text(shown.label)),
            ),
          ),
        ),
      );

  testWidgets('Copy List copies the issue as text to share', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await show(tester, issue);

    await tester.tap(find.text(AppStrings.copyList));
    await tester.pump();

    expect(copied, issue.shareText);
    expect(copied, contains('- lib/a.dart:3: 42'));
  });

  testWidgets('a finding code can fix alone offers its own fix', (
    tester,
  ) async {
    await show(
      tester,
      const QualityIssue(
        label: 'Dead parameters',
        findings: [
          QualityFinding(
            location: SourceLocation('/project/lib/a.dart', 3),
            text: 'label() · count · never passed',
            fix: SourceFix(AppStrings.removeParameter, []),
          ),
          QualityFinding(
            location: SourceLocation('/project/lib/a.dart', 9),
            text: 'width() · padding · always 4',
          ),
        ],
        rootPath: '/project',
      ),
    );

    expect(
      find.widgetWithText(CompactTextButton, AppStrings.removeParameter),
      findsWidgets,
    );
    // The finding code can't fix alone offers none
    expect(
      find.descendant(
        of: find.widgetWithText(LocationRow, 'width() · padding · always 4'),
        matching: find.byType(CompactTextButton),
      ),
      findsNothing,
    );
  });

  testWidgets('an issue without findings has nothing to copy', (tester) async {
    await show(
      tester,
      const QualityIssue(
        label: 'Missing pubspec.lock',
        guidance: 'Run pub get.',
      ),
    );

    expect(find.text(AppStrings.copyList), findsNothing);
  });

  testWidgets('builds only the findings in view', (tester) async {
    const count = 500;
    await show(
      tester,
      QualityIssue(
        label: 'Magic numbers',
        findings: [
          for (var line = 1; line <= count; line++)
            QualityFinding(
              location: SourceLocation('/project/lib/a.dart', line),
              text: '$line',
            ),
        ],
        rootPath: '/project',
      ),
    );

    expect(
      find.byType(LocationRow, skipOffstage: false).evaluate().length,
      lessThan(count),
    );
  });
}
