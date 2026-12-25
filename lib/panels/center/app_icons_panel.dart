import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/app_icon_review.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_icon_fix_controller.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/widget_services/app_icon_slot_tile.dart';
import 'package:fide/widget_services/center_page_header.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/app_icon_image.dart';
import 'package:fide/widgets/button_wrap.dart';
import 'package:fide/widgets/clickable.dart';
import 'package:fide/widgets/page_scroll_view.dart';
import 'package:fide/widgets/path_text.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel to review the open project's app icons: each
/// platform's icon and the problems fCheck finds with it, fixed in one
/// click by regenerating the icons from one master image.
class AppIconsPanel extends ConsumerWidget {
  /// Creates the review of the app icons of the project at
  /// [projectPath].
  const AppIconsPanel({super.key, required this.projectPath});

  /// The open project's root.
  final String projectPath;

  /// The title of the task regenerating the icons.
  static const String _regenerateTitle = QualityStrings.regenerateAppIcons;

  /// Image formats the fixer reads.
  static const List<String> _masterExtensions = [
    FileExtension.png,
    FileExtension.jpg,
    FileExtension.jpeg,
    FileExtension.webp,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewing = ref.watch(appIconReviewProvider);
    final review = reviewing.value;
    final issues = review?.issues ?? const <AppIconProblem>[];
    final master = review?.master;
    final fixing = ref.watch(appIconFixControllerProvider);

    return PageScrollView(
      children: [
        CenterPageHeader(
          CenterView.appIcons,
          analysis: appIconReviewProvider,
          subTitle: issues.isEmpty
              ? QualityStrings.everyPlatformIconChecksOut
              : AppStrings.problemsOnPlatforms(
                  issues.length.count(AppStrings.problemNoun),
                  review!.brokenPlatformCount.count(AppStrings.platformNoun),
                ),
        ),
        _masterCard(
          context,
          ref,
          projectPath,
          master,
          review?.brokenPlatforms ?? const [],
          fixing,
        ),
        for (final platform in review?.platforms ?? const [])
          _platformCard(context, ref, projectPath, platform, master, fixing),
      ],
    );
  }

  /// The image every icon is generated from, how to pick another one, and
  /// the button fixing it and every [broken] platform while nothing is
  /// [fixing].
  Widget _masterCard(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
    AppIconMaster? master,
    List<AppIconPlatformReview> broken,
    Set<String> fixing,
  ) {
    final readable = master != null && master.isReadable ? master.path : null;
    return ActionCard(
      icon: Icons.image_outlined,
      title: QualityStrings.masterImage,
      description: QualityStrings.fixesGenerateEveryIconFromThis(
        AppIconMaster.recommendedSize,
        AppIconMaster.recommendedSize,
      ),
      action: ButtonWrap(
        children: [
          SecondaryButton(
            icon: AppIcon.choose,
            label: AppStrings.choose,
            onPressed: () => _chooseMaster(ref, projectPath),
          ),
          PrimaryButton(
            icon: AppIcon.fix,
            label: AppStrings.fixAll,
            onPressed:
                master == null ||
                    fixing.isNotEmpty ||
                    (broken.isEmpty && !master.needsFix)
                ? null
                : () => _fix(
                    context,
                    ref,
                    projectPath,
                    broken,
                    master.path,
                    fixMaster: master.needsFix,
                  ),
          ),
        ],
      ),
      child: Row(
        spacing: AppSpacing.large,
        children: [
          Clickable(
            onTap: _onTap(ref, readable),
            onDoubleTap: _onDoubleTap(ref, readable),
            child: _preview(master?.path),
          ),
          Expanded(child: _masterFacts(context, projectPath, master)),
        ],
      ),
    );
  }

  /// Where [master] is, its size, and what is wrong with it, if anything.
  Widget _masterFacts(
    BuildContext context,
    String projectPath,
    AppIconMaster? master,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.tiny,
    children: [
      if (master == null)
        Text(
          QualityStrings.noImageYetChooseOne,
          style: AppTextStyle.secondary(context),
        )
      else
        PathText(master.path, rootPath: projectPath, selectable: true),
      if (master != null && master.isReadable)
        Text(
          AppStrings.widthHeightPx(master.width, master.height),
          style: AppTextStyle.secondary(context),
        ),
      if (master?.isTooSmall ?? false)
        StatusIndicator.tone(
          StatusTone.warning,
          label: QualityStrings.smallerThanTheLargestIcons,
        ),
      if (master?.isNotSquare ?? false)
        StatusIndicator.tone(
          StatusTone.warning,
          label: QualityStrings.notSquareTheCenterSquare,
        ),
    ],
  );

  /// [platform]'s issues, every one of its slots grouped as Xcode shows
  /// them, and the button fixing the issues from [master] while nothing
  /// is [fixing].
  Widget _platformCard(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
    AppIconPlatformReview platform,
    AppIconMaster? master,
    Set<String> fixing,
  ) {
    final selection = ref.watch(appIconSelectionProvider);
    return ActionCard(
      icon: CenterView.appIcons.icon,
      title: platform.label,
      action: !platform.hasIssues
          ? null
          : PrimaryButton(
              icon: AppIcon.fix,
              label: AppStrings.fix,
              onPressed: master == null || fixing.isNotEmpty
                  ? null
                  : () => _fix(context, ref, projectPath, [
                      platform,
                    ], master.path),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.large,
        children: [
          if (!platform.hasIssues)
            StatusIndicator.tone(
              StatusTone.success,
              label: QualityStrings.noIssues,
            )
          else
            for (final issue in platform.issues)
              StatusIndicator.tone(
                StatusTone.warning,
                label: '${issue.message}\n${issue.filePath}',
              ),
          for (final MapEntry(key: group, value: groupSlots)
              in platform.groups.entries) ...[
            Text(group, style: AppTextStyle.captionStrong),
            Wrap(
              spacing: AppSpacing.large,
              runSpacing: AppSpacing.large,
              children: [
                for (final slot in groupSlots) _buildTile(ref, slot, selection),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// The icon at [path] at preview size, or [fallback] when there is none.
  Widget _preview(String? path, {Widget? fallback}) {
    return AppIconImage(
      path: path,
      size: AppSize.appIconPreview,
      fallback:
          fallback ??
          const Icon(Icons.image_not_supported, size: AppSize.appIconPreview),
    );
  }

  /// The tile of [slot], filled when its file is the [selection]: a click
  /// shows its details, a double-click opens it.
  Widget _buildTile(WidgetRef ref, AppIconSlotInfo slot, String? selection) {
    final path = slot.readablePath;
    return AppIconSlotTile(
      slot: slot,
      isSelected: path != null && path == selection,
      onTap: _onTap(ref, path),
      onDoubleTap: _onDoubleTap(ref, path),
    );
  }

  /// Shows the details of the image at [path] on click; null without one.
  VoidCallback? _onTap(WidgetRef ref, String? path) =>
      path == null ? null : () => _select(ref, path);

  /// Opens the image at [path] on double-click; null without one.
  VoidCallback? _onDoubleTap(WidgetRef ref, String? path) =>
      path == null ? null : () => openFile(ref.read, path);

  /// Shows the details of the icon file at [path] in the Info tab.
  void _select(WidgetRef ref, String path) {
    ref.read(appIconSelectionProvider.notifier).set(path);
    showRightPanelTab(ref.read, RightPanelTab.info);
  }

  /// Lets the user pick the master image, starting in the project folder.
  Future<void> _chooseMaster(WidgetRef ref, String projectPath) async {
    final picked = await FilePicker.pickFile(
      dialogTitle: QualityStrings.masterImageForTheApp,
      initialDirectory: projectPath,
      type: FileType.custom,
      allowedExtensions: _masterExtensions,
    );
    final path = picked?.path;
    if (path != null) {
      ref.read(appIconMasterChoiceProvider.notifier).set(path);
    }
  }

  /// Regenerates the icons of [platforms] from the image at [masterPath],
  /// rewriting that image first when [fixMaster], the app blocked
  /// meanwhile by the task's dialog, which shows each step, then the
  /// outcome.
  Future<void> _fix(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
    List<AppIconPlatformReview> platforms,
    String masterPath, {
    bool fixMaster = false,
  }) async {
    final controller = ref.read(appIconFixControllerProvider.notifier);
    await BlockingTaskDialog.runToOutcome(
      context,
      title: _regenerateTitle,
      step: QualityStrings.readingTheMasterImage,
      run: (task) => controller.fix(
        projectPath,
        platforms,
        masterPath,
        fixMaster: fixMaster,
        task: task,
      ),
    );
  }
}
