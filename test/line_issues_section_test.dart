import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/panels/right/line_issues_section.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const location = SourceLocation('/project/lib/a.dart', 3);

  Future<void> show(WidgetTester tester, List<QualityIssue> issues) =>
      tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LineIssuesSection(issues: issues),
              ),
            ),
          ),
        ),
      );

  testWidgets('lists each finding with its own fix', (tester) async {
    await show(tester, const [
      QualityIssue(
        label: 'Dead parameters: 1 parameter',
        aiVerb: null,
        quickFixes: [QuickFix.removeDeadParameters],
        findings: [
          QualityFinding(
            location: location,
            text: 'label() · count · never passed',
            fix: SourceFix(AppStrings.removeParameter, []),
          ),
        ],
      ),
    ]);

    expect(find.text(AppStrings.onThisLine), findsOneWidget);
    expect(find.text('Dead parameters: 1 parameter'), findsOneWidget);
    expect(find.text('label() · count · never passed'), findsOneWidget);
    expect(find.text(AppStrings.removeParameter), findsWidgets);
    // The finding's own fix stands for the whole issue's
    expect(find.text(AppStrings.removeDeadParameters), findsNothing);
  });

  testWidgets('offers the issue\'s fixes when no finding has its own', (
    tester,
  ) async {
    await show(tester, const [
      QualityIssue(
        label: 'Members out of order',
        aiVerb: null,
        quickFixes: [QuickFix.sortMembers],
        findings: [QualityFinding(location: location, text: 'Cart')],
      ),
    ]);

    expect(
      find.widgetWithText(PrimaryButton, QuickFix.sortMembers.label),
      findsOneWidget,
    );
  });
}
