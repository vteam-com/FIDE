import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/platform_removal.dart';
import 'package:fide/providers/project_platforms_notifier.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/widgets/bullet_list.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run & Debug tab's button changing whether the project has the
/// platform picked there: Add Platform when it lacks it, what to do next
/// then, so the accent one; else Remove Platform, disabled while the
/// platform builds or runs, as its files are in use.
class PlatformSupportButton extends ConsumerWidget {
  /// Creates the button of [platform], which the project has when
  /// [isSupported].
  const PlatformSupportButton({
    super.key,
    required this.platform,
    required this.isSupported,
  });

  /// Whether the project has [platform]'s folder.
  final bool isSupported;

  /// The platform added or removed.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isSupported) {
      return Tooltip(
        message: RunStrings.addPlatformTooltip,
        child: PrimaryButton(
          label: RunStrings.addPlatform,
          onPressed: () => _add(context, ref),
        ),
      );
    }
    final isWorking = ref.watch(platformInUseProvider(platform));
    return Tooltip(
      message: isWorking
          ? RunStrings.platformIsBusy
          : RunStrings.removePlatformTooltip(platform.name),
      child: SecondaryButton(
        icon: AppIcon.delete,
        label: RunStrings.removePlatform,
        onPressed: isWorking ? null : () => _remove(context, ref),
      ),
    );
  }

  /// Adds the platform, the app blocked meanwhile: the pick says what the
  /// user wants, and nothing is overwritten, so nothing is asked.
  Future<void> _add(BuildContext context, WidgetRef ref) {
    final platforms = ref.read(projectPlatformsProvider.notifier);
    return BlockingTaskDialog.runToOutcome(
      context,
      title: AppStrings.addNamed(platform.displayName),
      step: RunStrings.creatingPlatform(platform.displayName),
      run: (task) => platforms.add(
        platform,
        cancel: task.cancelToken,
        onStep: task.report,
      ),
    );
  }

  /// Removes the platform once confirmed, the question telling what Git
  /// can't bring back, the app blocked meanwhile.
  Future<void> _remove(BuildContext context, WidgetRef ref) {
    final platforms = ref.read(projectPlatformsProvider.notifier);
    return BlockingTaskDialog.runToOutcome(
      context,
      title: AppStrings.removeNamed(platform.displayName),
      step: RunStrings.removingPlatform(platform.displayName),
      run: (task) => _removeConfirmed(platforms, task),
    );
  }

  /// Removes the platform through [platforms] once [task] confirms it;
  /// null when the user declines.
  Future<ActionOutcome?> _removeConfirmed(
    ProjectPlatformsNotifier platforms,
    BlockingTask task,
  ) async {
    final removal = await platforms.removalOf(platform);
    final confirmed =
        !task.isCancelled &&
        await task.confirm(
          [
            RunStrings.removePlatformQuestion(
              platform.displayName,
              platform.name,
            ),
            _undoOf(removal),
          ].join('\n\n'),
          confirmLabel: AppStrings.remove,
        );
    return !confirmed || task.isCancelled ? null : platforms.remove(platform);
  }

  /// What brings [removal]'s files back, or the ones nothing does.
  static String _undoOf(PlatformRemoval removal) {
    if (!removal.isInGit) return RunStrings.nothingBringsItBack;
    if (removal.isUndoable) return RunStrings.gitBringsItBack;
    return RunStrings.gitLacksFiles(
      BulletList.text(
        AgentReports.listed(removal.lost, AppMetric.lostFilesListed),
      ),
    );
  }
}
