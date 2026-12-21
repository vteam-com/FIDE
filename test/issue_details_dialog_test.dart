import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/issue_details_dialog.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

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

  Future<void> show(WidgetTester tester, QualityIssue shown) => pumpApp(
    tester,
    IssueDetailsDialog(issue: shown, title: Text(shown.label)),
  );

  testWidgets('Copy Findings copies the issue as text to share', (
    tester,
  ) async {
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

    await tester.tap(find.text(AppStrings.copyFindings));
    await tester.pump();

    expect(copied, issue.shareText);
    expect(copied, contains('- lib/a.dart:3: 42'));
  });

  group('a layers issue shows the architecture graph', () {
    const layers = QualityIssue(
      label: 'Layers',
      findings: [
        QualityFinding(
          location: SourceLocation('/project/lib/a.dart', 1),
          text: 'cycle',
        ),
      ],
      rootPath: '/project',
      domain: fcheck.AnalyzerDomain.layers,
    );
    final showLabel = AppStrings.showView(AppStrings.architecture);

    test('pictured by the Architecture view alone', () {
      expect(CenterView.picturing(layers), CenterView.architecture);
      expect(CenterView.picturing(issue), isNull);
    });

    testWidgets('from its details, closing them', (tester) async {
      final container = await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => IssueRow.showDetails(context, layers),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(showLabel));
      await tester.pumpAndSettle();

      expect(find.byType(IssueDetailsDialog), findsNothing);
      expect(container.read(centerViewProvider), CenterView.architecture);
    });

    testWidgets('from its row', (tester) async {
      final container = await pumpApp(tester, const IssueRow(layers));

      await tester.tap(find.byTooltip(showLabel));
      await tester.pump();

      expect(container.read(centerViewProvider), CenterView.architecture);
    });

    testWidgets('never for another issue', (tester) async {
      await pumpApp(tester, const IssueRow(issue));

      expect(find.byTooltip(showLabel), findsNothing);
    });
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
            fix: SourceFix(QualityStrings.removeParameter, []),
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
      find.widgetWithText(CompactTextButton, QualityStrings.removeParameter),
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

    expect(find.text(AppStrings.copyFindings), findsNothing);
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
