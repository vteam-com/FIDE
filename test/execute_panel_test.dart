import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/build_artifacts.dart';
import 'package:fide/models/debug_state.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/panels/left/execute_panel.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/widget_inspector_notifier.dart';
import 'package:fide/models/inspector_node.dart';
import 'package:fide/models/inspector_property.dart';
import 'package:fide/models/inspector_state.dart';
import 'package:fide/models/inspector_tree.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/widget_details.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:fide/services/build_artifacts_inspector.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widget_services/widget_tree_view.dart';
import 'package:fide/widgets/platform_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The platform whose app is debugged.
const FlutterPlatform _debugged = FlutterPlatform.macos;

/// The side panel's size.
const Size _panelSize = Size(300, 900);

/// Reads [artifacts] as every platform's build output.
class _Artifacts implements BuildArtifactsInspector {
  _Artifacts([this.artifacts = BuildArtifacts.pending]);

  /// The build output read.
  final BuildArtifacts artifacts;

  @override
  Future<BuildArtifacts> inspect(
    String projectPath,
    FlutterPlatform platform,
  ) => Future.value(artifacts);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A debugger whose app runs on [_debugged] alone.
class _DebuggerOfOne extends DebuggerNotifier {
  _DebuggerOfOne(super.platform);

  @override
  DebugState build() => platform == _debugged
      ? DebugState(status: DebugStatus.running, runId: platform.debugActionId)
      : const DebugState();
}

/// An inspector of [_debugged]'s app showing a tree, its `Text` picked
/// with its details read.
class _InspectorOfOne extends WidgetInspectorNotifier {
  _InspectorOfOne(super.platform);

  @override
  InspectorState build() => platform != _debugged
      ? const InspectorState()
      : InspectorState(
          isAttached: true,
          tree: InspectorTree(
            const InspectorNode(
              id: 'root',
              type: 'RootWidget',
              children: [
                InspectorNode(
                  id: 'title',
                  type: 'Text',
                  text: 'Hello',
                  location: SourceLocation('/p/lib/home.dart', 12),
                ),
              ],
            ),
          ),
          selectedId: 'title',
          details: const WidgetDetails(
            id: 'title',
            properties: [InspectorProperty('maxLines', '2')],
            width: 120,
            height: 20.5,
            constraints: 'BoxConstraints(0.0<=w<=Infinity, h=20.5)',
            flexFactor: 1,
            flexFit: 'loose',
          ),
        );
}

void main() {
  late Directory project;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    project = Directory.systemTemp.createTempSync('execute_panel_test');
    for (final platform in [FlutterPlatform.macos, FlutterPlatform.ios]) {
      Directory('${project.path}/${platform.name}').createSync();
    }
    addTearDown(() => project.deleteSync(recursive: true));
  });

  /// Pumps the tab, [_debugged] picked, its build output [artifacts];
  /// returns its container.
  Future<ProviderContainer> pumpPanel(
    WidgetTester tester, {
    BuildArtifacts artifacts = BuildArtifacts.pending,
  }) async {
    tester.view.physicalSize = _panelSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hostPlatformProvider.overrideWithValue(FlutterPlatform.macos),
          appIconReviewProvider.overrideWith((_) async => null),
          buildArtifactsInspectorProvider.overrideWithValue(
            _Artifacts(artifacts),
          ),
          debuggerProvider.overrideWith2(_DebuggerOfOne.new),
          widgetInspectorProvider.overrideWith2(_InspectorOfOne.new),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(body: ExecutePanel(projectPath: project.path)),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ExecutePanel)),
    );
    await container.read(selectedPlatformProvider.notifier).select(_debugged);
    await tester.pumpAndSettle();
    return container;
  }

  /// Picks [platform] in the picker atop the tab.
  Future<void> pick(WidgetTester tester, FlutterPlatform platform) async {
    await tester.tap(
      find.byTooltip(
        AppStrings.platformLabel(platform.displayName, configured: true),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the picker heads the tab, every pane below it being the '
      'platform picked, its debugger included', (tester) async {
    await pumpPanel(tester);

    final pickerBottom = tester.getBottomLeft(find.byType(PlatformSelector)).dy;
    for (final title in ['Clean', 'Build', 'Debug', 'Call Stack', 'Watch']) {
      expect(find.text(title), findsOneWidget, reason: title);
      expect(tester.getTopLeft(find.text(title)).dy, greaterThan(pickerBottom));
    }
    expect(find.text('Variables'), findsOneWidget);
    expect(find.text('Breakpoints'), findsOneWidget);
  });

  testWidgets('a debugged app shows its widgets, the one picked with '
      'its place, layout and properties; a branch folds', (tester) async {
    final container = await pumpPanel(tester);

    expect(find.text('Widgets'), findsOneWidget);
    expect(find.text('Widget Details'), findsOneWidget);
    // In the tree, and heading the details
    expect(find.text('Text "Hello"'), findsOneWidget);
    expect(find.text('Text'), findsOneWidget);
    expect(
      find.text(
        '120 × 20.5 · BoxConstraints(0.0<=w<=Infinity, h=20.5) · '
        'flex 1, loose',
      ),
      findsOneWidget,
    );
    expect(find.text('maxLines: 2'), findsOneWidget);
    expect(
      find.byTooltip('${AppStrings.selectWidgetMode} (OFF)'),
      findsWidgets,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(WidgetTreeView),
        matching: find.byIcon(Icons.expand_more),
      ),
    );
    await tester.pumpAndSettle();

    expect(container.read(widgetInspectorProvider(_debugged)).collapsed, {
      'root',
    });
    expect(find.text('Text "Hello"'), findsNothing);
  });

  testWidgets('another platform shows its own debugger: Watch and '
      'Breakpoints, no Call Stack while its app is not debugged', (
    tester,
  ) async {
    final container = await pumpPanel(tester);

    await pick(tester, FlutterPlatform.ios);

    expect(container.read(selectedPlatformProvider), FlutterPlatform.ios);
    expect(find.text('Call Stack'), findsNothing);
    expect(find.text('Variables'), findsNothing);
    expect(find.text('Watch'), findsOneWidget);
    expect(find.text('Breakpoints'), findsOneWidget);

    await pick(tester, _debugged);

    expect(find.text('Call Stack'), findsOneWidget);
  });

  testWidgets('a platform built tells its app: when, its size and its '
      'path from the project, whose menu holds the actions of a path', (
    tester,
  ) async {
    const app = 'build/macos/Build/Products/Release/Demo.app';
    await pumpPanel(
      tester,
      artifacts: BuildArtifacts(
        location: '${project.path}/$app',
        size: '2.0 KB',
        lastBuildTime: '2026-12-15 12:51:26',
      ),
    );

    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.textContaining('Demo.app', findRichText: true), findsWidgets);
    expect(find.textContaining(AppStrings.revealIn), findsNothing);

    await tester.tap(find.byTooltip(AppStrings.moreActions));
    await tester.pumpAndSettle();

    expect(find.textContaining(AppStrings.revealIn), findsOneWidget);
    expect(find.text(AppStrings.copyFullPath), findsOneWidget);
    expect(find.text(AppStrings.copyRelativePath), findsOneWidget);
    expect(find.text(AppStrings.openInFide), findsNothing);
  });

  testWidgets('a platform never built has no folder to reveal', (tester) async {
    await pumpPanel(
      tester,
      artifacts: const BuildArtifacts(
        size: 'Not built',
        lastBuildTime: 'Never',
      ),
    );

    expect(find.text('Never'), findsOneWidget);
    expect(find.byTooltip(AppStrings.moreActions), findsNothing);
  });
}
