import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/folder_size.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_disk_usage.dart';
import 'package:fide/models/pub_cache_gc_report.dart';
import 'package:fide/models/shared_disk_usage.dart';
import 'package:fide/providers/disk_usage_providers.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/widget_services/disk_usage_group.dart';
import 'package:fide/widget_services/disk_usage_row.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Packages tab's Disk Usage, telling the engineer where the disk
/// goes and what can be freed: the open project's folder, each top folder
/// the largest first with its share, the folders builds write offering
/// Clean; then what every project shares, the Flutter SDK, the Dart SDK
/// it bundles, the pub cache, offering Remove Unused (`dart pub cache
/// gc`) while it holds packages no project uses, and the analysis cache.
/// Measured off the UI thread by kept providers, which the tab's ring
/// follows and its refresh measures again.
class DiskUsageView extends ConsumerWidget {
  /// Creates the Disk Usage view.
  const DiskUsageView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Inset as the packages above it are, the titles off the pane's edge,
    // scrolling within its pane, which leaves the scrolling to it
    return PanelScrollView(
      children: [
        DiskUsageGroup<ProjectDiskUsage?>(
          title: PackageStrings.thisProject,
          usage: ref.watch(projectDiskUsageProvider),
          totalOf: (usage) => usage?.totalBytes ?? 0,
          rowsOf: (usage) =>
              usage == null ? const [] : _projectRows(context, ref, usage),
        ),
        DiskUsageGroup<SharedDiskUsage>(
          title: PackageStrings.sharedByEveryProject,
          usage: ref.watch(sharedDiskUsageProvider),
          totalOf: (usage) => usage.totalBytes,
          rowsOf: (usage) => _sharedRows(context, ref, usage),
        ),
      ],
    );
  }

  /// The rows of the project's top folders, then of the files directly
  /// in it; Clean on the folders builds write.
  List<Widget> _projectRows(
    BuildContext context,
    WidgetRef ref,
    ProjectDiskUsage usage,
  ) {
    final total = usage.totalBytes;
    final isCleaning = ref.watch(RunActions.cleaningProvider);
    return [
      for (final folder in usage.folders)
        _folderRow(context, ref, folder, total, isCleaning: isCleaning),
      if (usage.filesBytes > 0)
        DiskUsageRow(
          name: PackageStrings.filesInProjectFolder,
          bytes: usage.filesBytes,
          path: usage.root,
          icon: Icon(FileIconUtils.iconOf(FileCategory.other)),
          wholeBytes: total,
        ),
    ];
  }

  /// The row of the project's top [folder], of the project's [total]:
  /// a folder builds write tells so and offers Clean, disabled while
  /// [isCleaning].
  Widget _folderRow(
    BuildContext context,
    WidgetRef ref,
    FolderSize folder,
    int total, {
    required bool isCleaning,
  }) {
    final isRegenerated = ProjectDiskUsage.regeneratedFolders.contains(
      folder.name,
    );
    return DiskUsageRow(
      name: folder.name,
      bytes: folder.bytes,
      path: folder.path,
      wholeBytes: total,
      note: isRegenerated ? PackageStrings.regeneratedFolderNote : null,
      actions: [
        if (isRegenerated)
          CompactTextButton(
            icon: AppIcon.clean,
            label: AppStrings.clean,
            tooltip: AppStrings.cleanDescription,
            onPressed: isCleaning ? null : () => _clean(context, ref),
          ),
      ],
    );
  }

  /// The rows of the folders every project shares, those found.
  List<Widget> _sharedRows(
    BuildContext context,
    WidgetRef ref,
    SharedDiskUsage usage,
  ) {
    final total = usage.totalBytes;
    final unused = usage.unused;
    return [
      if (usage.flutterSdk case final flutter?)
        DiskUsageRow(
          name: AppStrings.flutterSdk,
          bytes: flutter.bytes,
          path: flutter.path,
          wholeBytes: total,
        ),
      if (usage.dartSdk case final dart?)
        DiskUsageRow(
          name: PackageStrings.dartSdk,
          bytes: dart.bytes,
          path: dart.path,
          note: PackageStrings.dartSdkNote,
          depth: 1,
        ),
      if (usage.pubCache case final cache?)
        DiskUsageRow(
          name: PackageStrings.pubCache,
          bytes: cache.bytes,
          path: cache.path,
          wholeBytes: total,
          note: PackageStrings.pubCacheNote,
          facts: [
            if (unused != null && unused.bytes > 0)
              PackageStrings.unusedFact(unused.bytes.readableSize),
          ],
          actions: [
            if (unused != null && unused.bytes > 0)
              CompactTextButton(
                icon: AppIcon.delete,
                label: PackageStrings.removeUnused,
                tooltip: PackageStrings.removeUnusedTooltip,
                onPressed: () => _removeUnused(context, ref, unused),
              ),
          ],
        ),
      if (usage.analysisCache case final cache?)
        DiskUsageRow(
          name: PackageStrings.analysisCache,
          bytes: cache.bytes,
          path: cache.path,
          wholeBytes: total,
          note: PackageStrings.analysisCacheNote,
        ),
    ];
  }

  /// Cleans the project as the Run & Debug tab's Clean does, its output in
  /// the bottom panel, then measures the project again.
  static Future<void> _clean(BuildContext context, WidgetRef ref) async {
    await RunActions.clean(ref);
    if (context.mounted) ref.invalidate(projectDiskUsageProvider);
  }

  /// Prunes the pub cache of [unused] once confirmed, the app blocked
  /// meanwhile, then tells how much it freed.
  static Future<void> _removeUnused(
    BuildContext context,
    WidgetRef ref,
    PubCacheGcReport unused,
  ) async {
    final notifier = ref.read(sharedDiskUsageProvider.notifier);
    await BlockingTaskDialog.runToOutcome(
      context,
      title: PackageStrings.removeUnusedPackages,
      step: PackageStrings.runningPubCacheGc,
      run: (task) async {
        final confirmed = await task.confirm(
          PackageStrings.removeUnusedQuestion(
            unused.bytes.readableSize,
            unused.activeProjects.count(AppStrings.projectNoun),
          ),
          confirmLabel: PackageStrings.removeUnused,
        );
        return confirmed ? notifier.removeUnused() : null;
      },
    );
  }
}
