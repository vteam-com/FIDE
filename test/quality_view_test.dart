import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/issue_details_dialog.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:fide/widget_services/quality_view.dart';
import 'package:fide/widgets/ai_button.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test_support.dart';

void main() {
  const root = '/project';
  const score = 90;

  /// What `dart analyze` prints for an unused import and two deprecated
  /// uses.
  const output = '''
Analyzing project...

warning - lib/a.dart:1:8 - Unused import: 'dart:io'. - unused_import
   info - lib/b.dart:3:1 - 'Foo' is deprecated. - deprecated_member_use
   info - lib/c.dart:5:1 - 'Foo' is deprecated. - deprecated_member_use

3 issues found.
''';

  /// Pumps the Quality view, `dart analyze` having printed [printed].
  Future<void> pump(WidgetTester tester, String printed) async {
    final analysis = DartAnalysis.parse(printed, rootPath: root);
    await pumpApp(
      tester,
      const QualityView(),
      overrides: [
        projectQualityProvider.overrideWithValue(
          ProjectQuality(score: score, issues: analysis.issues),
        ),
        dartAnalysisProvider.overrideWith((_) async => analysis),
      ],
    );
    await tester.pumpAndSettle();
  }

  /// The `dart analyze` section.
  Finder dartAnalyze() => find.byType(OutputPanel);

  testWidgets('dart analyze badges its diagnostics and offers Fix', (
    tester,
  ) async {
    await pump(tester, output);

    // The header lays out its variants, each with the same counter
    expect(
      {
        for (final counter in tester.widgetList<ContainerCounter>(
          find.descendant(
            of: dartAnalyze(),
            matching: find.byType(ContainerCounter),
          ),
        ))
          counter.count,
      },
      {3},
    );
    // Not the AI's: Fix opens the fixes the overview offers
    expect(
      find.descendant(of: dartAnalyze(), matching: find.byType(AiButton)),
      findsNothing,
    );
    expect(
      find
          .descendant(of: dartAnalyze(), matching: find.text(AppStrings.fix))
          .hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('Fix opens the How to Fix of the most serious issue', (
    tester,
  ) async {
    await pump(tester, output);

    await tester.tap(
      find
          .descendant(of: dartAnalyze(), matching: find.text(AppStrings.fix))
          .hitTestable(),
    );
    await tester.pumpAndSettle();

    final dialog = tester.widget<IssueDetailsDialog>(
      find.byType(IssueDetailsDialog),
    );
    expect(
      dialog.issue,
      DartAnalysis.parse(output, rootPath: root).issues.first,
    );
  });

  testWidgets('a clean analysis has neither badge nor Fix', (tester) async {
    await pump(tester, 'Analyzing project...\nNo issues found!\n');

    expect(
      find.descendant(of: dartAnalyze(), matching: find.text(AppStrings.fix)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: dartAnalyze(),
        matching: find.byType(ContainerCounter),
      ),
      findsNothing,
    );
  });
}
