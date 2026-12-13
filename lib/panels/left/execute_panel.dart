import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/left/platform_info_section.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/command_action_list.dart';
import 'package:fide/widget_services/command_output.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/platform_selector.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run tab: the platform picked, what it needs, then its one-click
/// build, run and clean actions ([RunActions]) and their output.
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
  }

  @override
  Widget build(BuildContext context) {
    final currentProjectPath = widget.projectPath;
    final platform = ref.watch(selectedPlatformProvider);

    final supportedPlatforms = ref
        .watch(projectConfigReaderProvider)
        .platforms(currentProjectPath);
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
          projectPath: currentProjectPath,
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
        CommandOutput(
          logKey: RunActions.logKeyOf(platform),
          errorSource: AppStrings.aiErrorsOfApp,
        ),
      ],
    );
  }
}
