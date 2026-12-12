import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/app_title_bar.dart';
import 'package:fide/widget_services/quality_score_button.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The light bulb before the score while something needs fixing.
const Key _bulb = Key('keyQualityBulb');

/// The score button beside the project's name.
final Finder _score = find.byType(QualityScoreButton);

/// A container with a project open whose quality is [quality].
ProviderContainer _container(ProjectQuality quality) => ProviderContainer(
  overrides: [
    projectLoadedProvider.overrideWith((_) => true),
    currentProjectPathProvider.overrideWith((_) => '/demo'),
    projectQualityProvider.overrideWithValue(quality),
  ],
);

/// Pumps the title bar under [container].
Future<void> _pumpTitleBar(
  WidgetTester tester,
  ProviderContainer container,
) async {
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: Scaffold(body: AppTitleBar(menus: [])),
      ),
    ),
  );
}

void main() {
  testWidgets('the score opens the overview and the Info tab', (tester) async {
    final container = _container(
      const ProjectQuality(
        score: AppMetric.warningScoreThreshold,
        issues: [QualityIssue(label: 'Dart analyzer: 1 error')],
      ),
    );
    await _pumpTitleBar(tester, container);

    expect(find.byKey(_bulb), findsOneWidget);
    expect(
      find.descendant(
        of: _score,
        matching: find.text('${AppMetric.warningScoreThreshold}%'),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Tooltip>(
            find.descendant(of: _score, matching: find.byType(Tooltip)).first,
          )
          .message,
      'Quality ${AppMetric.warningScoreThreshold}%\nDart analyzer: 1 error',
    );

    await tester.tap(_score);
    // The title bar's double click to zoom holds a tap until it times out
    await tester.pump(kDoubleTapTimeout);

    expect(container.read(centerViewProvider), CenterView.overview);
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.test);
    expect(container.read(testViewProvider), TestView.quality);
    expect(container.read(SidePanel.left.visibleProvider), true);
  });

  testWidgets('the score alone while nothing needs fixing', (tester) async {
    await _pumpTitleBar(
      tester,
      _container(const ProjectQuality(score: AppMetric.maxScore, issues: [])),
    );

    expect(find.byKey(_bulb), findsNothing);
    expect(
      find.descendant(
        of: _score,
        matching: find.text('${AppMetric.maxScore}%'),
      ),
      findsOneWidget,
    );
  });
}
