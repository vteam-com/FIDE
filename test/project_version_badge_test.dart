import 'package:fide/models/project_metrics.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/app_title_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The badge of the open project's version in the title bar.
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
    expect(
      find.descendant(
        of: find.byKey(_version),
        matching: find.text('v2.2.1+3'),
      ),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.byKey(_version)).dx,
      greaterThan(tester.getTopRight(find.text('demo')).dx),
    );
  });

  testWidgets('a project without a version shows no badge', (tester) async {
    await _pumpTitleBar(tester, ProjectMetrics.empty);

    expect(find.byKey(_version), findsNothing);
  });
}
