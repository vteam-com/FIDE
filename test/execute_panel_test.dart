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
import 'package:fide/models/app_frame.dart';
import 'package:fide/models/performance_state.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:fide/providers/performance_notifier.dart';
import 'package:fide/widgets/frame_chart.dart';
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

import 'open_project_helper.dart';
import 'test_files.dart';
import 'widget_test_support.dart';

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

/// The performance of [_debugged]'s app: a quick frame, then a slow one,
/// which rebuilt a `Text` twice.
class _PerformanceOfOne extends PerformanceNotifier {
  _PerformanceOfOne(super.platform);

  @override
  PerformanceState build() => platform != _debugged
      ? const PerformanceState()
      : const PerformanceState(
          isAttached: true,
          countsRebuilds: true,
          isRecording: true,
          frames: [
            AppFrame(
              number: 1,
              build: Duration(milliseconds: 2),
              raster: Duration(milliseconds: 3),
            ),
            AppFrame(
              number: 2,
              build: Duration(milliseconds: 40),
              raster: Duration(milliseconds: 5),
              rebuilt: [
                RebuiltWidget(
                  name: 'Text',
                  location: SourceLocation('/p/lib/home.dart', 12),
                  count: 2,
                ),
              ],
            ),
          ],
        );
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
  final project = useTempDir('execute_panel_test');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    for (final platform in [FlutterPlatform.macos, FlutterPlatform.ios]) {
      Directory('${project().path}/${platform.name}').createSync();
    }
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
    final container = await pumpApp(
      tester,
      ExecutePanel(projectPath: project().path),
      overrides: [
        hostPlatformProvider.overrideWithValue(FlutterPlatform.macos),
        appIconReviewProvider.overrideWith((_) async => null),
        buildArtifactsInspectorProvider.overrideWithValue(
          _Artifacts(artifacts),
        ),
        debuggerProvider.overrideWith2(_DebuggerOfOne.new),
        performanceProvider.overrideWith2(_PerformanceOfOne.new),
        widgetInspectorProvider.overrideWith2(_InspectorOfOne.new),
      ],
      theme: AppTheme.darkTheme,
    );
    openProjectAt(container, project().path);
    await container.read(selectedPlatformProvider.notifier).select(_debugged);
    await tester.pumpAndSettle();
    return container;
  }

  /// Picks [platform] in the picker atop the tab.
  Future<void> pick(WidgetTester tester, FlutterPlatform platform) async {
    await tester.tap(
      find.byTooltip(
        RunStrings.platformLabel(platform.displayName, configured: true),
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
      find.byTooltip('${RunStrings.selectWidgetMode} (OFF)'),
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

  testWidgets('an app run shows its frames, how many are slow and the '
      'widgets rebuilt, a frame picked in the chart alone', (tester) async {
    await pumpPanel(tester);
    // Room for the rows of a pane among so many
    tester.view.physicalSize = _panelSize * 2;
    await tester.pumpAndSettle();

    expect(find.text('Performance'), findsOneWidget);
    expect(find.text('2 frames · 1 slow · longest 40.0 ms'), findsOneWidget);
    expect(find.text('Text · 2 rebuilds'), findsOneWidget);
    expect(find.byTooltip('${RunStrings.recordFrames} (ON)'), findsWidgets);

    // The first bar, in the first of the chart's slots
    final chart = tester.getTopLeft(find.byType(FrameChart));
    await tester.tapAt(chart + const Offset(1, 1));
    await tester.pumpAndSettle();

    expect(find.text('Frame 1 · build 2.0 ms · raster 3.0 ms'), findsOneWidget);
    expect(find.text('Text · 2 rebuilds'), findsNothing);
    expect(find.text(RunStrings.performanceNoRebuild), findsOneWidget);

    await pick(tester, FlutterPlatform.ios);
    expect(find.text('Performance'), findsNothing);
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
        location: '${project().path}/$app',
        size: '2.0 KB',
        lastBuildTime: '2026-12-15 12:51:26',
      ),
    );

    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.textContaining('Demo.app', findRichText: true), findsWidgets);
    expect(find.textContaining(EditorStrings.revealIn), findsNothing);

    // The path's row ends the platform's pane, scrolled into view
    await tester.ensureVisible(find.byTooltip(AppStrings.moreActions));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.moreActions));
    await tester.pumpAndSettle();

    expect(find.textContaining(EditorStrings.revealIn), findsOneWidget);
    expect(find.text(EditorStrings.copyFullPath), findsOneWidget);
    expect(find.text(EditorStrings.copyRelativePath), findsOneWidget);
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
