import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/command_runs.dart';
import 'package:fide/models/debug_readiness.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/debug_readiness_provider.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widget_services/debug_target.dart';
import 'package:fide/widget_services/debug_toolbar.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'platform_test_support.dart';
import 'widget_test_support.dart';

/// The Play button shown while nothing is debugged.
const Key _play = Key('keyStartDebugging');

/// The readiness of debugging on Linux from a Mac: it can't start.
final DebugReadiness _linuxOnMac = DebugReadiness.of(
  FlutterPlatform.linux,
  isConfigured: true,
  canBuild: false,
  cannotBuildReason: FlutterPlatform.linux.cannotBuildOn(FlutterPlatform.macos),
  lastBuildFailed: false,
  analyzeErrors: 0,
);

/// The readiness of debugging on macOS with nothing known in the way.
final DebugReadiness _ready = DebugReadiness.of(
  FlutterPlatform.macos,
  isConfigured: true,
  canBuild: true,
  cannotBuildReason: '',
  lastBuildFailed: false,
  analyzeErrors: 0,
);

/// Tells the debug run starting, and keeps what it is asked to stop.
class _StartingRunner extends ToldCommandRunner {
  _StartingRunner(super.runs);

  /// The actions asked to stop.
  final List<String> stopped = [];

  @override
  void stop(String id) => stopped.add(id);

  /// Ends every run.
  void end() => state = const CommandRuns();
}

/// Pumps the toolbar and what it targets, nothing debugged, debugging being
/// [readiness], the commands run by [runner] when given; returns its
/// container.
Future<ProviderContainer> _pumpToolbar(
  WidgetTester tester,
  DebugReadiness readiness, {
  CommandRunner? runner,
}) async {
  SharedPreferences.setMockInitialValues({});
  final container = await pumpApp(
    tester,
    const Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [DebugToolbar(), DebugTarget()],
      ),
    ),
    overrides: [
      debugReadinessProvider.overrideWithValue(readiness),
      debugTargetProvider.overrideWith((_, _) => null),
      if (runner != null) commandRunnerProvider.overrideWith(() => runner),
    ],
    theme: AppTheme.lightTheme,
  );
  return container;
}

/// The Play button.
CompactIconButton _playButton(WidgetTester tester) =>
    tester.widget<CompactIconButton>(find.byKey(_play));

void main() {
  testWidgets('Play is green when nothing is known in the way of debugging', (
    tester,
  ) async {
    await _pumpToolbar(tester, _ready);

    expect(find.byKey(_play), findsOneWidget);
    expect(
      _playButton(tester).fill,
      StatusTone.success.glyphOnWorkspace(AppTheme.lightTheme.colorScheme),
    );
    expect(_playButton(tester).icon, AppIcon.play);
    expect(find.byTooltip(_ready.tooltip), findsOneWidget);
  });

  testWidgets('Play turns into Stop while the debug run starts, stopping '
      'it, and back once it ended', (tester) async {
    final id = _ready.platform.debugActionId;
    final runner = _StartingRunner(
      CommandRuns(statuses: {id: ActionStatus.running}),
    );
    await _pumpToolbar(tester, _ready, runner: runner);

    expect(find.byKey(_play), findsNothing);
    final stop = find.byTooltip('Stop Debug');
    expect(
      find.descendant(of: stop, matching: find.byIcon(AppIcon.stop)),
      findsOneWidget,
    );
    await tester.tap(stop);
    expect(runner.stopped, [id]);

    runner.end();
    await tester.pump();
    expect(stop, findsNothing);
    expect(_playButton(tester).icon, AppIcon.play);
  });

  testWidgets('the label names the device and build mode the toolbar '
      'targets, Chrome for the web', (tester) async {
    await _pumpToolbar(tester, _ready);
    expect(find.text('macOS · Debug'), findsOneWidget);

    await _pumpToolbar(
      tester,
      DebugReadiness.of(
        FlutterPlatform.web,
        isConfigured: true,
        canBuild: true,
        cannotBuildReason: '',
        lastBuildFailed: false,
        analyzeErrors: 0,
      ),
    );
    expect(find.text('Chrome · Debug'), findsOneWidget);
  });

  testWidgets('the label opens the left panel on the Run & Debug tab', (
    tester,
  ) async {
    final container = await _pumpToolbar(tester, _ready);
    container.read(SidePanel.left.visibleProvider.notifier).set(false);
    container
        .read(activeLeftPanelTabProvider.notifier)
        .set(LeftPanelTab.folder);

    await tester.tap(find.text('macOS · Debug'));
    await tester.pump();

    expect(container.read(SidePanel.left.visibleProvider), isTrue);
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.run);
    expect(find.byTooltip(LeftPanelTab.run.tooltip), findsOneWidget);
  });

  testWidgets('Play is orange and crossed out on a platform the computer '
      'cannot build, and shows the Run & Debug tab without starting a run', (
    tester,
  ) async {
    final container = await _pumpToolbar(tester, _linuxOnMac);

    await tester.tap(find.byKey(_play));
    await tester.pump();

    expect(
      _playButton(tester).fill,
      StatusTone.warning.glyphOnWorkspace(AppTheme.lightTheme.colorScheme),
    );
    expect(_playButton(tester).icon, AppIcon.playBlocked);
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.run);
    expect(find.byTooltip(_linuxOnMac.tooltip), findsOneWidget);
  });
}
