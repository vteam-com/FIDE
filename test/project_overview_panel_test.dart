import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/cocoa_pods_migration.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/panels/center/project_overview_panel.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/strings_view_notifier.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widgets/inline_spinner.dart';
import 'package:fide/widgets/review_button.dart';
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

  testWidgets('tells CocoaPods in the platforms card, with an Apple app', (
    tester,
  ) async {
    await _pump(
      tester,
      platforms: {FlutterPlatform.android, FlutterPlatform.ios},
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Swift packages'), findsNothing);
    final card = find.ancestor(
      of: find.text('Supported platforms'),
      matching: find.byType(SectionPanel),
    );
    expect(
      find.descendant(of: card, matching: find.text('No CocoaPods')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text('Every plugin uses Swift Package Manager'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('tells which Apple apps still have a Podfile', (tester) async {
    await _pump(
      tester,
      platforms: {FlutterPlatform.ios, FlutterPlatform.macos},
      cocoaPods: const CocoaPodsMigration(
        projectPath: '/work/app',
        podPlatforms: {FlutterPlatform.ios},
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('CocoaPods can go'), findsOneWidget);
    expect(find.text('Podfile in iOS'), findsOneWidget);
  });

  testWidgets('every summing card reviews its view or tab, Localization '
      'opening the Strings tab on its Localization view', (tester) async {
    await _pump(tester, platforms: {FlutterPlatform.android});
    expect(tester.takeException(), isNull);
    expect(find.text('Explore'), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProjectOverviewPanel)),
    );
    Finder reviewOf(String title) => find.descendant(
      of: find.ancestor(
        of: find.text(title),
        matching: find.byType(SectionPanel),
      ),
      matching: find.byType(ReviewButton),
    );

    await tester.ensureVisible(reviewOf(AppStrings.localization));
    await tester.tap(reviewOf(AppStrings.localization));
    await tester.pumpAndSettle();
    expect(container.read(activeRightPanelTabProvider), RightPanelTab.strings);
    expect(container.read(stringsViewProvider), StringsView.localization);

    await tester.ensureVisible(reviewOf(AppStrings.architecture));
    await tester.tap(reviewOf(AppStrings.architecture));
    await tester.pumpAndSettle();
    expect(container.read(centerViewProvider), CenterView.architecture);
    expect(
      tester.widget<ReviewButton>(reviewOf(AppStrings.architecture)).icon,
      CenterView.architecture.icon,
    );
  });

  testWidgets('leaves CocoaPods out without an Apple app', (tester) async {
    await _pump(
      tester,
      platforms: {FlutterPlatform.android, FlutterPlatform.web},
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('CocoaPods'), findsNothing);
    expect(find.textContaining('Swift Package Manager'), findsNothing);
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
