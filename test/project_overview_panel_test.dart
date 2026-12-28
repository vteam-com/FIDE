import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/cocoa_pods_migration.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/health_indicators.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/panels/center/center_panel.dart';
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
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_surface.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_files.dart';
import 'widget_test_support.dart';

/// fCheck's metrics of a one-file project.
late ProjectMetrics _code;

/// Shows the overview of a project on [platforms] whose Apple apps are as
/// [cocoaPods] says, in [panel].
Future<void> _pump(
  WidgetTester tester, {
  required Set<FlutterPlatform> platforms,
  CocoaPodsMigration cocoaPods = CocoaPodsMigration.none,
  Widget panel = const ProjectOverviewPanel(),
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
  await pumpApp(
    tester,
    panel,
    overrides: [
      projectOverviewProvider.overrideWith((_) async => overview),
      projectQualityProvider.overrideWithValue(
        const ProjectQuality(score: AppMetric.maxScore, issues: []),
      ),
      healthIndicatorsProvider.overrideWith(
        (_) async => const HealthIndicators(hasPubspecLock: true),
      ),
      colorContrastProvider.overrideWith((_) async => null),
      appIconReviewProvider.overrideWith((_) async => null),
    ],
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    final project = tempDir('overview');
    File('${project.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
    writeFile('${project.path}/lib/main.dart', 'void main() {}\n');
    _code = AnalyzeFolder(project).analyze();
  });

  testWidgets('heads the overview with the quality score and its verdict, '
      'the code\'s facts at a glance', (tester) async {
    await _pump(tester, platforms: {FlutterPlatform.android});
    expect(tester.takeException(), isNull);
    expect(find.byType(ScoreRing), findsOneWidget);
    expect(find.text(QualityStrings.allChecksPass), findsOneWidget);
    expect(find.text(QualityStrings.atAGlance), findsOneWidget);
    expect(find.textContaining('Dart file'), findsOneWidget);
  });

  testWidgets('sits on the side panels\' surface', (tester) async {
    await _pump(
      tester,
      platforms: {FlutterPlatform.android},
      panel: const CenterPanel(),
    );
    expect(
      find.ancestor(
        of: find.byType(ProjectOverviewPanel),
        matching: find.byType(PanelSurface),
      ),
      findsOneWidget,
    );
  });

  for (final (width, isBeside) in [(1100.0, true), (700.0, false)]) {
    testWidgets('tallies ${isBeside ? 'at the end of' : 'under'} the headline '
        'when $width wide', (tester) async {
      tester.view
        ..physicalSize = Size(width, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, platforms: {FlutterPlatform.android});
      expect(tester.takeException(), isNull);
      final headline = tester.getRect(find.text(QualityStrings.allChecksPass));
      final tally = tester.getRect(find.text(RunStrings.errors));
      expect(tally.left > headline.right, isBeside);
      expect(
        tester.getRect(find.text(QualityStrings.atAGlance)).top,
        greaterThan(tally.bottom),
      );
    });
  }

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
      find.descendant(
        of: allGood,
        matching: find.text('Platforms · 2 of 6 · Android, iOS'),
      ),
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
      of: find.text(QualityStrings.worthALook),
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
    Finder rowOf(String label) => find.ancestor(
      of: find.textContaining(label),
      matching: find.byType(OverviewMeasureRow),
    );
    // The row lays out its Review once, beside its score or alone
    Future<void> review(String label) async {
      await tester.ensureVisible(rowOf(label));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: rowOf(label),
              matching: find.byTooltip(QualityStrings.review),
            )
            .hitTestable(),
      );
      await tester.pumpAndSettle();
    }

    await review(AppStrings.architecture);
    expect(container.read(centerViewProvider), CenterView.architecture);

    await review(QualityStrings.projectSetup);
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.test);
    expect(container.read(testViewProvider), TestView.quality);

    await review(QualityStrings.platforms);
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.run);
  });

  testWidgets('At a glance opens the architecture graph from its layers', (
    tester,
  ) async {
    await _pump(tester, platforms: {FlutterPlatform.android});
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProjectOverviewPanel)),
    );
    final show = find
        .byTooltip(AppStrings.showView(AppStrings.architecture))
        .hitTestable();
    await tester.ensureVisible(show);
    await tester.pumpAndSettle();

    await tester.tap(show);
    await tester.pumpAndSettle();

    expect(container.read(centerViewProvider), CenterView.architecture);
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
    await pumpApp(
      tester,
      const ProjectOverviewPanel(),
      overrides: [
        loadingProjectPathProvider.overrideWith(
          () => Settable((_) => '/work/app'),
        ),
        colorContrastProvider.overrideWith((_) async => null),
        appIconReviewProvider.overrideWith((_) async => null),
      ],
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Loading app…'), findsOneWidget);
    expect(find.byType(LoadingIndicator), findsOneWidget);
  });
}
