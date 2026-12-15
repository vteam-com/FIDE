import 'package:fide/models/run_view.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/left/platform_info_section.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/run_view_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/command_action_list.dart';
import 'package:fide/widget_services/debug_view.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/platform_selector.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run & Debug tab, showing one of two views picked from its sub
/// tabs: Launch, the platform picked, what it needs, then its one-click
/// build, run and clean actions ([RunActions]), whose output shows in the
/// bottom panel; or Debug, the app debugged ([DebugView]).
class ExecutePanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const ExecutePanel({super.key, required this.projectPath});

  /// The open project's root.
  final String projectPath;

  @override
  ConsumerState<ExecutePanel> createState() => _ExecutePanelState();
}

class _ExecutePanelState extends ConsumerState<ExecutePanel> {
  @override
  void initState() {
    super.initState();
    ref.read(selectedPlatformProvider.notifier).load();
    ref.read(runViewProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(runViewProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubTabBar<RunView>(
          values: RunView.values,
          selected: view,
          onSelected: ref.read(runViewProvider.notifier).select,
        ),
        Expanded(
          child: switch (view) {
            RunView.launch => _LaunchView(projectPath: widget.projectPath),
            RunView.debug => const DebugView(),
          },
        ),
      ],
    );
  }
}

/// The Launch view: the platform picked, what it needs, then its actions,
/// or why it can't build here.
class _LaunchView extends ConsumerWidget {
  const _LaunchView({required this.projectPath});

  /// The open project's root.
  final String projectPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(selectedPlatformProvider);
    final supportedPlatforms = ref
        .watch(projectConfigReaderProvider)
        .platforms(projectPath);
    final isSupported = supportedPlatforms.contains(platform);
    final host = ref.watch(hostPlatformProvider);
    final canBuild = platform.canBuildOn(host);

    return PanelScrollView(
      children: [
        PlatformSelector(
          supportedPlatforms: supportedPlatforms,
          selectedPlatform: platform,
          onPlatformSelected: ref
              .read(selectedPlatformProvider.notifier)
              .select,
        ),
        PlatformInfoSection(
          selectedPlatform: platform,
          isSupported: isSupported,
          canBuild: canBuild,
          projectPath: projectPath,
        ),
        if (isSupported && canBuild)
          CommandActionList(
            actions: RunActions.actionsFor(ref, platform),
            logKey: RunActions.logKeyOf(platform),
          )
        else
          OutlinedSurface(
            child: StatusIndicator.tone(
              StatusTone.info,
              label: isSupported
                  ? platform.cannotBuildOn(host)
                  : platform.enableInstructions,
            ),
          ),
      ],
    );
  }
}
