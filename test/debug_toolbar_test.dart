import 'package:fide/models/debug_readiness.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/run_view.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/debug_readiness_provider.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/run_view_notifier.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widget_services/debug_toolbar.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Pumps the toolbar, nothing debugged, debugging being [readiness];
/// returns its container.
Future<ProviderContainer> _pumpToolbar(
  WidgetTester tester,
  DebugReadiness readiness,
) async {
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        debugReadinessProvider.overrideWithValue(readiness),
        debugTargetProvider.overrideWith((_) => null),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: Center(child: DebugToolbar())),
      ),
    ),
  );
  return ProviderScope.containerOf(tester.element(find.byType(DebugToolbar)));
}

/// The color of the Play button's glyph.
Color? _playColor(WidgetTester tester) =>
    tester.widget<CompactIconButton>(find.byKey(_play)).color;

void main() {
  testWidgets('Play is green when nothing is known in the way of debugging', (
    tester,
  ) async {
    await _pumpToolbar(tester, _ready);

    expect(find.byKey(_play), findsOneWidget);
    expect(
      _playColor(tester),
      StatusTone.success.glyphOnWorkspace(AppTheme.lightTheme.colorScheme),
    );
    expect(find.byTooltip(_ready.tooltip), findsOneWidget);
  });

  testWidgets('Play is orange on a platform the computer cannot build, and '
      'opens the Launch view without starting a run', (tester) async {
    final container = await _pumpToolbar(tester, _linuxOnMac);
    container.read(runViewProvider.notifier).select(RunView.debug);

    await tester.tap(find.byKey(_play));
    await tester.pump();

    expect(
      _playColor(tester),
      StatusTone.warning.glyphOnWorkspace(AppTheme.lightTheme.colorScheme),
    );
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.run);
    expect(container.read(runViewProvider), RunView.launch);
    expect(find.byTooltip(_linuxOnMac.tooltip), findsOneWidget);
  });
}
