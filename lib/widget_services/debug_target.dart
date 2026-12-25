import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/debug_readiness_provider.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/widget_services/debug_toolbar.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the [DebugToolbar] targets, as `macOS · Debug`: the device the
/// Run & Debug tab's platform runs its app on
/// ([FlutterPlatform.deviceName]), then the build mode, debug, as Play
/// only debugs; dimmed text after the toolbar, as the project's version,
/// in a compact text button showing the left panel's Run & Debug tab,
/// where that platform is picked, as the View menu's item does; nothing
/// without a project.
class DebugTarget extends ConsumerWidget {
  /// Creates the button.
  const DebugTarget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(
      debugReadinessProvider.select((readiness) => readiness?.platform),
    );
    if (platform == null) return const SizedBox.shrink();
    return CompactTextButton.content(
      tooltip: LeftPanelTab.run.tooltip,
      onPressed: () => switchLeftPanelTab(ref.read, LeftPanelTab.run),
      content: Text(
        [platform.deviceName, RunStrings.debug].join(AppStrings.factSeparator),
        maxLines: 1,
        style: AppTextStyle.secondaryBody(context),
      ),
    );
  }
}
