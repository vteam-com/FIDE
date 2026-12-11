import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/widgets/busy_bar.dart';
import 'package:fide/widgets/loading_actions_log.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The progress of the steps [loadingActionsProvider] reports, such as a
/// project loading or being created: the bar, the log of each step, then
/// [failureMessage] once a step has failed. The [BusyBar] is the one
/// indicator while steps run; the log marks the steps done.
class LoadingActionsProgress extends ConsumerWidget {
  /// Creates the progress view, telling [failureMessage] on a failure.
  const LoadingActionsProgress({super.key, required this.failureMessage});

  /// Shown under the log, in the error color, once a step has failed.
  final String failureMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.watch(loadingActionsProvider);
    final hasFailed = actions.any(
      (action) => action.status == LoadingStatus.failed,
    );
    final isRunning =
        !hasFailed &&
        (actions.isEmpty ||
            actions.any((action) => action.status == LoadingStatus.pending));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xLarge,
      children: [
        // Its height kept once done, so the log doesn't move
        Visibility.maintain(visible: isRunning, child: const BusyBar()),
        if (actions.isNotEmpty) LoadingActionsLog(actions: actions),
        if (hasFailed)
          Text(
            failureMessage,
            style: StatusTone.error.toned(context, AppTextStyle.body),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}
