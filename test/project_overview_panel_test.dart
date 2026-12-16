import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/cocoa_pods_migration.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/panels/center/project_overview_panel.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/test_view_notifier.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/overview_measure_row.dart';
import 'package:fide/widgets/inline_spinner.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// fCheck's metrics of a one-file project.
late ProjectMetrics _code;

/// Shows the overview of a project on [platforms] whose Apple apps are as
/// [cocoaPods] says.
Future<void> _pump(
  WidgetTester tester, {
  required Set<FlutterPlatform> platforms,
  CocoaPodsMigration cocoaPods = CocoaPodsMigration.none,
}) async {
  SharedPreferences.setMockInitialValues({});
  final overview = ProjectOverview(
    code: _code,
    languages: const [],
    platforms: platforms,
    cocoaPods: cocoaPods,
    translations: const [],
    analyzedFrom: DateTime.now(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectOverviewProvider.overrideWith((_) async => overview),
        projectQualityProvider.overrideWithValue(
          const ProjectQuality(score: AppMetric.maxScore, issues: []),
        ),
        colorContrastProvider.overrideWith((_) async => null),
        appIconReviewProvider.overrideWith((_) async => null),
      ],
      child: const MaterialApp(home: Scaffold(body: ProjectOverviewPanel())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    final project = Directory.systemTemp.createTempSync('overview');
    File('${project.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
    File('${project.path}/lib/main.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() {}\n');
    _code = AnalyzeFolder(project).analyze();
    project.deleteSync(recursive: true);
  });

  testWidgets('heads the overview with the quality score and its verdict, '
      'the code\'s facts at a glance', (tester) async {
    await _pump(tester, platforms: {FlutterPlatform.android});
    expect(tester.takeException(), isNull);
    expect(find.byType(ScoreRing), findsOneWidget);
    expect(find.text(AppStrings.allChecksPass), findsOneWidget);
    expect(find.text(AppStrings.atAGlance), findsOneWidget);
    expect(find.textContaining('Dart file'), findsOneWidget);
  });

  testWidgets('lists an Apple app off CocoaPods as all good', (tester) async {
    await _pump(
      tester,
      platforms: {FlutterPlatform.android, FlutterPlatform.ios},
    );
    expect(tester.takeException(), isNull);
    final allGood = find.ancestor(
      of: find.text(AppStrings.allGood),
      matching: find.byType(SectionPanel),
    );
    expect(
      find.descendant(of: allGood, matching: find.text('Platforms · 2 of 6')),
      findsOneWidget,
    );
  });

  testWidgets('lists what is left of CocoaPods as worth a look, with its '
      'fix', (tester) async {
    await _pump(
      tester,
      platforms: {FlutterPlatform.ios, FlutterPlatform.macos},
      cocoaPods: const CocoaPodsMigration(
        projectPath: '/work/app',
        podPlatforms: {FlutterPlatform.ios},
      ),
    );
    expect(tester.takeException(), isNull);
    final worthALook = find.ancestor(
      of: find.text(AppStrings.worthALook),
      matching: find.byType(SectionPanel),
    );
    expect(
      find.descendant(
        of: worthALook,
        matching: find.text('CocoaPods still set up for iOS'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Platforms'), findsNothing);
  });

  testWidgets('a measure\'s Review opens its view or tab', (tester) async {
    await _pump(tester, platforms: {FlutterPlatform.android});
    expect(tester.takeException(), isNull);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProjectOverviewPanel)),
    );
    Finder reviewOf(String label) => find.descendant(
      of: find.ancestor(
        of: find.textContaining(label),
        matching: find.byType(OverviewMeasureRow),
      ),
      matching: find.byTooltip(AppStrings.review),
    );

    await tester.ensureVisible(reviewOf(AppStrings.architecture));
    await tester.tap(reviewOf(AppStrings.architecture));
    await tester.pumpAndSettle();
    expect(container.read(centerViewProvider), CenterView.architecture);

    await tester.ensureVisible(reviewOf(AppStrings.quality));
    await tester.tap(reviewOf(AppStrings.quality));
    await tester.pumpAndSettle();
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.test);
    expect(container.read(testViewProvider), TestView.quality);

    await tester.ensureVisible(reviewOf(AppStrings.platforms));
    await tester.tap(reviewOf(AppStrings.platforms));
    await tester.pumpAndSettle();
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.run);
  });

  testWidgets('copies the facts at a glance', (tester) async {
    await _pump(tester, platforms: {FlutterPlatform.android});
    expect(tester.takeException(), isNull);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is CopyButton && widget.text().contains('Dart file'),
      ),
      findsWidgets,
    );
  });

  testWidgets('leaves CocoaPods out without an Apple app', (tester) async {
    await _pump(
      tester,
      platforms: {FlutterPlatform.android, FlutterPlatform.web},
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('CocoaPods'), findsNothing);
  });

  testWidgets('shows a project loading centered, as the side panels do', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          loadingProjectPathProvider.overrideWith(
            () => Settable((_) => '/work/app'),
          ),
          colorContrastProvider.overrideWith((_) async => null),
          appIconReviewProvider.overrideWith((_) async => null),
        ],
        child: const MaterialApp(home: Scaffold(body: ProjectOverviewPanel())),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Loading app…'), findsOneWidget);
    expect(find.byType(InlineSpinner), findsOneWidget);
  });
}
