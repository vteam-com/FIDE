import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/debug_command.dart';
import 'package:fide/models/debug_state.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/debug_readiness_provider.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/header_actions.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The commands of the debugger of the platform the Run & Debug tab shows
/// ([shownDebuggerProvider]) in the title bar, midway between the project
/// and the panel buttons, in sight whatever the panels show: while its app
/// is debugged, Continue while paused, else Pause, the steps, Hot Reload,
/// Hot Restart, then Stop; otherwise Play, starting a debug run
/// ([RunActions.startDebugging]): a filled circle, green when
/// [debugReadinessProvider] knows no problem, orange when it knows one,
/// its Play crossed out when the run can't start, its tooltip telling
/// which, turning into a red Stop at once as the run starts.
/// `DebugTarget` tells, after it, what it targets.
class DebugToolbar extends ConsumerWidget {
  /// Creates the toolbar.
  const DebugToolbar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debug = ref.watch(shownDebuggerProvider);
    return debug.isAttached ? _DebugControls(debug) : const _PlayButton();
  }
}

/// The commands on the app [debug] tells of.
class _DebugControls extends ConsumerWidget {
  const _DebugControls(this.debug);

  /// The debugger's state.
  final DebugState debug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The debugger shown when pressed, never one captured at build
    DebuggerNotifier debugger() => shownDebugger(ref.read);
    // Continue and Pause share a place: whichever applies
    final shown = DebugCommand.values.where(
      (command) =>
          command !=
          (debug.isPaused ? DebugCommand.pause : DebugCommand.resume),
    );
    return HeaderActions(
      children: [
        for (final command in shown)
          CompactIconButton(
            icon: command.icon,
            tooltip: command.tooltip,
            onPressed: command.appliesTo(debug)
                ? () => debugger().run(command)
                : null,
          ),
        for (final kind in HotReload.values)
          CompactIconButton(
            icon: kind.icon,
            tooltip: kind.tooltip,
            onPressed: () => debugger().hotReload(kind),
          ),
        CompactIconButton(
          icon: AppIcon.stop,
          tooltip: AppStrings.stop,
          color: StatusTone.error.glyphOnWorkspace(
            Theme.of(context).colorScheme,
          ),
          onPressed: () => debugger().stop(),
        ),
      ],
    );
  }
}

/// Play, starting a debug run of the open project, in a circle filled in
/// its readiness's tone, crossed out when the run can't start, which then
/// only shows the Run & Debug tab saying why. Once pressed it is the run's
/// Stop, in a red circle, from the build until the app's debugger attaches,
/// whose commands then take its place; the Run & Debug tab's ring shows the
/// run starting.
class _PlayButton extends ConsumerWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readiness = ref.watch(debugReadinessProvider);
    if (readiness == null) return const SizedBox.shrink();
    final running = ref.watch(
      RunActions.debugRunningProvider(readiness.platform),
    );
    final colors = Theme.of(context).colorScheme;
    if (running) {
      return CompactIconButton(
        key: const Key('keyStopDebugging'),
        icon: AppIcon.stop,
        tooltip: RunStrings.stopTask(RunStrings.debug),
        fill: StatusTone.error.glyphOnWorkspace(colors),
        onPressed: () => RunActions.stopDebugging(ref, readiness.platform),
      );
    }
    final tone = readiness.isReady ? StatusTone.success : StatusTone.warning;
    return CompactIconButton(
      key: const Key('keyStartDebugging'),
      icon: readiness.canStart ? AppIcon.play : AppIcon.playBlocked,
      tooltip: readiness.tooltip,
      fill: tone.glyphOnWorkspace(colors),
      onPressed: () => RunActions.startDebugging(ref),
    );
  }
}
