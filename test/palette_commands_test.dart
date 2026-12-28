import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/palette_entry.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/test_view_notifier.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/widget_services/native_menu_builder.dart';
import 'package:fide/widget_services/palette_commands.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test_support.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// What the palette offers from [context] and [ref].
  List<PaletteCommand> commandsOf(BuildContext context, WidgetRef ref) =>
      paletteCommands(
        context,
        ref,
        menus: NativeMenuBuilder(context: context, ref: ref).buildMenus(),
      );

  testWidgets('offers the menus\' enabled commands without a project, not the '
      'palette itself', (tester) async {
    final (context, ref) = await pumpContext(tester);
    final commands = commandsOf(context, ref);
    final labels = [for (final command in commands) command.label];

    expect(labels, containsAll(['Settings', 'Zoom In', 'Close Project']));
    expect(labels, isNot(contains('Go to File')));
    expect(labels, isNot(contains('Run Command')));
    // Disabled: no app runs
    expect(labels, isNot(contains('Hot Reload')));
    expect(commands.map((command) => command.group), isNot(contains('Test')));
  });

  testWidgets('runs a test action after showing where its output goes', (
    tester,
  ) async {
    final tests = _FakeTestRunner();
    final (context, ref) = await pumpContext(
      tester,
      overrides: [
        currentProjectPathProvider.overrideWithValue('/project'),
        testRunnerProvider.overrideWithValue(tests),
      ],
    );
    final commands = commandsOf(context, ref);
    // Not configured for any platform, the project can only be cleaned
    expect(
      [
        for (final command in commands)
          if (command.group.startsWith('Run & Debug')) command.label,
      ],
      ['Clean'],
    );

    commands.singleWhere((command) => command.label == 'Validate Tests').run();
    await tester.pumpAndSettle();

    expect(tests.checked, ['/project']);
    expect(ref.read(activeLeftPanelTabProvider), LeftPanelTab.test);
    expect(ref.read(testViewProvider), TestView.tests);

    // Lets the run's status reset
    await tester.pump(AppDuration.messageError);
  });
}

/// Records the projects whose test structure is checked.
class _FakeTestRunner extends Fake implements TestRunner {
  /// The projects checked, in order.
  final List<String> checked = [];

  @override
  Future<int> reportStructure(String projectPath, BuildOutput output) async {
    checked.add(projectPath);
    return 0;
  }
}
