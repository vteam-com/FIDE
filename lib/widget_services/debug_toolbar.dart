import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/debug_command.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The debugger's commands in the title bar while an app is debugged, at
/// its left after the project, above the Run & Debug tab's Debug view, in
/// sight whatever the panels show: Continue while paused, else Pause,
/// the steps, Hot Reload, Hot Restart, then Stop; nothing otherwise.
class DebugToolbar extends ConsumerWidget {
  /// Creates the toolbar.
  const DebugToolbar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debug = ref.watch(debuggerProvider);
    if (!debug.isAttached) return const SizedBox.shrink();
    final debugger = ref.read(debuggerProvider.notifier);
    // Continue and Pause share a place: whichever applies
    final shown = DebugCommand.values.where(
      (command) =>
          command !=
          (debug.isPaused ? DebugCommand.pause : DebugCommand.resume),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tiny,
      children: [
        for (final command in shown)
          CompactIconButton(
            icon: command.icon,
            tooltip: command.tooltip,
            onPressed: command.appliesTo(debug)
                ? () => debugger.run(command)
                : null,
          ),
        for (final kind in HotReload.values)
          CompactIconButton(
            icon: kind.icon,
            tooltip: kind.tooltip,
            onPressed: () => debugger.hotReload(kind),
          ),
        CompactIconButton(
          icon: AppIcon.stop,
          tooltip: AppStrings.stop,
          color: StatusTone.error.readableIn(Theme.of(context).colorScheme),
          onPressed: debugger.stop,
        ),
      ],
    );
  }
}
