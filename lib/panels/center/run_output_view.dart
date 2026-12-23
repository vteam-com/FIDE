import 'package:fide/constants/app_strings.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:fide/widget_services/command_output.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The bottom panel's Output: the console of the Run & Debug tab's builds
/// and runs on the platform picked, filling the panel as a pane headed by
/// the platform's name, with the output's filters and actions.
class RunOutputView extends ConsumerWidget {
  /// Creates the view.
  const RunOutputView({super.key});

  /// Names the split holding the console.
  static const String _splitId = 'runOutput';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final platform = ref.watch(selectedPlatformProvider);
    final logKey = RunActions.logKeyOf(platform);
    final hasText = ref.watch(
      commandRunnerProvider.select((runs) => !runs.logOf(logKey).isEmpty),
    );
    if (!hasText) return const EmptyLabel(RunStrings.noRunOutput);
    return SplitPanes(
      id: _splitId,
      panes: [
        SplitPane.section(
          logKey,
          CommandOutput(
            logKey: logKey,
            errorSource: RunStrings.aiErrorsOfApp,
            platform: platform,
            title: platform.displayName,
          ),
        ),
      ],
    );
  }
}
