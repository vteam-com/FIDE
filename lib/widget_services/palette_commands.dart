import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/palette_entry.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/debug_readiness_provider.dart';
import 'package:fide/providers/overview_navigation.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The commands the palette offers now: those of [menus], then the Run &
/// Debug tab's actions on the platform picked there and the Test tab's,
/// each named as its button is, so a command is found by the name it has
/// where the user knows it from.
///
/// Only what can start now is listed: not a menu item disabled, a build
/// this computer can't make, nor an action already running.
List<PaletteCommand> paletteCommands(
  BuildContext context,
  WidgetRef ref, {
  required List<PlatformMenu> menus,
}) {
  final runs = ref.read(commandRunnerProvider);

  /// The commands of the [actions] of [group] that can start, each run
  /// once [show] showed where its output goes.
  Iterable<PaletteCommand> commandsOf(
    String group,
    List<PanelAction> actions, {
    VoidCallback? show,
  }) => [
    for (final action in actions)
      if (action.onRun case final run? when !runs.isRunning(action.id))
        PaletteCommand(
          label: action.title,
          group: group,
          icon: action.icon,
          run: () {
            show?.call();
            run();
          },
        ),
  ];

  final readiness = ref.read(debugReadinessProvider);
  final projectPath = ref.read(currentProjectPathProvider);
  return [
    ...PaletteCommand.ofMenus(
      menus,
      // The palette itself
      except: const {RunStrings.goToFileCommand, RunStrings.runCommand},
    ),
    if (readiness != null)
      ...commandsOf(
        [
          AppStrings.runAndDebug,
          readiness.platform.displayName,
        ].join(AppStrings.factSeparator),
        RunActions.actionsFor(
          ref,
          readiness.platform,
          canBuild: readiness.canStart,
        ),
      ),
    if (projectPath != null)
      ...commandsOf(
        AppStrings.test,
        TestRuns.actionsFor(context, ref, projectPath),
        show: () => showTestView(ref.read, TestView.tests),
      ),
  ];
}
