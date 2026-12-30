import 'package:fide/panels/left/platform_info_section.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/performance_notifier.dart';
import 'package:fide/providers/project_platforms_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/command_action_buttons.dart';
import 'package:fide/widget_services/debug_panes.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/platform_selector.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run & Debug tab: the platform picker atop it, as the tab of each
/// platform, then everything of the platform picked, as each platform
/// builds, runs and debugs its own app: its Clean, Build, Run, Profile and
/// Debug buttons ([RunActions]), whose output shows in the bottom panel, and
/// its build ([PlatformInfoSection]), then its debugger's panes
/// ([DebugPanes]).
class ExecutePanel extends ConsumerWidget {
  /// Creates the panel.
  const ExecutePanel({super.key, required this.projectPath});

  /// Names the split, so its shares are kept apart.
  static const String _splitId = 'run';

  /// Names the platform's pane within the split.
  static const String _platformPaneId = 'platform';

  /// The open project's root.
  final String projectPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(selectedPlatformProvider);
    final supportedPlatforms = ref.watch(projectPlatformsProvider);
    final isSupported = supportedPlatforms.contains(platform);
    final canBuild = platform.canBuildOn(ref.watch(hostPlatformProvider));
    final isAttached = ref.watch(
      debuggerProvider(platform).select((debug) => debug.isAttached),
    );
    final isMeasured = ref.watch(
      performanceProvider(platform).select((app) => app.isAttached),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeaderBar(
          child: PlatformSelector(
            supportedPlatforms: supportedPlatforms,
            selectedPlatform: platform,
            onPlatformSelected: ref
                .read(selectedPlatformProvider.notifier)
                .select,
          ),
        ),
        Expanded(
          child: SplitPanes(
            id: _splitId,
            panes: [
              SplitPane(
                _platformPaneId,
                PanelScrollView(
                  children: [
                    PlatformInfoSection(
                      selectedPlatform: platform,
                      isSupported: isSupported,
                      canBuild: canBuild,
                      projectPath: projectPath,
                      actions: CommandActionButtons(
                        actions: RunActions.actionsFor(
                          ref,
                          platform,
                          canBuild: isSupported && canBuild,
                        ),
                        logKey: RunActions.logKeyOf(platform),
                      ),
                    ),
                  ],
                ),
              ),
              ...DebugPanes.of(
                platform,
                isAttached: isAttached,
                isMeasured: isMeasured,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
