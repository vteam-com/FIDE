import 'package:fide/models/project_metrics.dart';
import 'package:fide/models/recent_project_facts.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/app_command.dart';
import 'package:fide/widget_services/app_title_bar.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The open project's version in the title bar.
const Key _version = Key('keyProjectVersion');

/// Pumps the title bar with a project open whose metrics are [metrics].
Future<void> _pumpTitleBar(WidgetTester tester, ProjectMetrics metrics) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        projectLoadedProvider.overrideWith((_) => true),
        currentProjectPathProvider.overrideWith((_) => '/demo'),
        projectMetricsProvider.overrideWithBuild((_, _) => metrics),
      ],
      child: const MaterialApp(
        home: Scaffold(body: AppTitleBar(menus: [])),
      ),
    ),
  );
}

void main() {
  testWidgets('the title bar shows the project version after its name', (
    tester,
  ) async {
    await _pumpTitleBar(tester, const ProjectMetrics(version: '2.2.1+3'));

    expect(find.text('demo'), findsOneWidget);
    expect(find.byKey(_version), findsOneWidget);
    expect(find.text('v2.2.1+3'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(_version)).dx,
      greaterThan(tester.getTopRight(find.text('demo')).dx),
    );
  });

  testWidgets('a project without a version shows none', (tester) async {
    await _pumpTitleBar(tester, ProjectMetrics.empty);

    expect(find.byKey(_version), findsNothing);
  });

  testWidgets('the recent projects menu lists each version and last change', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectLoadedProvider.overrideWith((_) => true),
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          projectMetricsProvider.overrideWithBuild(
            (_, _) => const ProjectMetrics(version: '2.2.1+3'),
          ),
          mruFoldersProvider.overrideWithBuild((_, _) => ['/demo', '/other']),
          accessibleMruFoldersProvider.overrideWith((_) => {'/demo', '/other'}),
          projectIconPathProvider.overrideWith((_, _) async => null),
          recentProjectFactsProvider.overrideWith(
            (_, path) async => RecentProjectFacts(
              versionLabel: path == '/other' ? 'v1.0.0' : 'stale',
              lastModified: DateTime.now().subtract(const Duration(days: 3)),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: AppTitleBar(menus: [])),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('demo'));
    // The title bar's double-click action holds the tap meanwhile
    await tester.pump(kDoubleTapTimeout);
    await tester.pumpAndSettle();

    expect(find.text('other'), findsOneWidget);
    expect(find.text('v1.0.0 · 3 days ago'), findsOneWidget);
    // The open project's entry shows its version as the title does
    expect(find.text('v2.2.1+3 · 3 days ago'), findsOneWidget);
    expect(find.textContaining('stale'), findsNothing);
    // Go to File stays in the File menu and on its keys
    expect(find.text(AppCommand.quickOpen.label), findsNothing);
    expect(find.text(AppCommand.openFile.label), findsOneWidget);
  });
}
