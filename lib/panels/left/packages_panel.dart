import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/dialogs/quick_fix_prompts.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/package_lists.dart';
import 'package:fide/models/package_resolution.dart';
import 'package:fide/models/packages_findings.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/disk_usage_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_inline_controller.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/widget_services/disk_usage_view.dart';
import 'package:fide/widget_services/package_changelog_view.dart';
import 'package:fide/widget_services/packages_card.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/center_view_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/open_in_fide_button.dart';
import 'package:fide/widgets/open_on_site_button.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/quick_fix_icon.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/titled_group.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_indent.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The left panel's Packages tab, its findings copied from its header to
/// share ([PackagesFindings]): described by the [PackagesCard]'s lines, as the overview's card shows them, then the dead packages,
/// nothing of the project using them, each removed by its Remove once its
/// review is open, then the packages to review (a newer version
/// published, or a security advisory, retraction or discontinuation),
/// each opening its review: its health and what its new releases change,
/// read from its changelog, then upgraded on its own by its Upgrade once
/// reviewed; then those whose newer version something holds back, each
/// naming who (the Flutter SDK, another package, an override, the SDK
/// installed) and forced past it by its Override once reviewed, should
/// the user choose so; then the packages up to date;
/// each list split into the dependencies and the dev dependencies, each
/// package showing its score and opening its review. Below, in a pane of
/// its own, folding to its header, the disk the project and the folders
/// every project shares take ([DiskUsageView]), measured again by the
/// panel's refresh.
///
/// The check belongs to `packageUpdatesProvider` and the health to
/// `packageHealthProvider`, both kept, so the tab's ring shows them
/// running whichever tab is selected; the panel's refresh is only
/// disabled meanwhile.
class PackagesPanel extends ConsumerStatefulWidget {
  /// Creates the Packages tab.
  const PackagesPanel({super.key, required this.projectPath});

  /// The open project's root.
  final String projectPath;

  @override
  ConsumerState<PackagesPanel> createState() => _PackagesPanelState();
}

class _PackagesPanelState extends ConsumerState<PackagesPanel> {
  /// Names the tab's split, keeping its shares and folds.
  static const String _splitId = 'packages';

  /// The pane of the packages, above the disk usage.
  static const String _packagesPaneId = 'packages';

  /// The packages whose review is open, by name.
  final Set<String> _open = {};

  @override
  Widget build(BuildContext context) {
    final projectPath = widget.projectPath;
    final updates = ref.watch(packageUpdatesProvider);
    // Watched, so the rows show the scores, who holds them and what moves
    // with them once read
    ref.watch(packageHealthProvider);
    ref.watch(lastValueOf(packageResolutionProvider));
    final checking = ref.watch(packagesBusyProvider);
    final canUpgrade = updates.value?.upgradable.isNotEmpty ?? false;
    // The dead packages' analysis, created here, as the lists follow it
    ref.watch(deadPackagesProvider);
    final lists = ref.watch(packageListsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeaderBar(
          child: Row(
            children: [
              Text(LeftPanelTab.packages.label, style: AppTextStyle.title),
              OpenInFideButton(path: ProjectPaths(projectPath).pubspec),
              const CenterViewButton(CenterView.packageDependencies),
              const Spacer(),
              // Every upgradable package at once, as the issues offer it,
              // confirmed alike; only while one can be
              if (canUpgrade)
                CompactTextButton(
                  label: PackageStrings.upgradeAll,
                  tooltip: PackageStrings.upgradeAllTooltip,
                  onPressed: checking
                      ? null
                      : () => applyQuickFix(
                          context,
                          ref,
                          QuickFix.upgradePackages,
                        ),
                ),
              // The findings to hand another developer, once checked
              if (lists != null)
                CopyButton.findings(text: () => _findings(lists)),
              // The tab's ring shows the check: only disabled meanwhile
              RefreshButton(onPressed: checking ? null : _refresh),
            ],
          ),
        ),
        Expanded(
          child: SplitPanes(
            id: _splitId,
            panes: [
              SplitPane(
                _packagesPaneId,
                ProjectAnalysisView(
                  analysis: updates,
                  isRinged: true,
                  loadingMessage: PackageStrings.checkingPubDev,
                  failedAction: PackageStrings.checkThePackages,
                  builder: (_) => PanelScrollView(
                    children: [
                      const PackagesCard(),
                      if (lists != null) _packages(lists),
                    ],
                  ),
                ),
              ),
              // Apart from the check, so it shows offline too
              const SplitPane.section(
                PackageStrings.diskUsage,
                SectionPanel(
                  title: PackageStrings.diskUsage,
                  icon: Icons.storage,
                  isScrollable: true,
                  child: DiskUsageView(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The findings [lists] holds, as text to share, headed by the project's
  /// name.
  String _findings(PackageLists lists) => PackagesFindings(
    lists: lists,
    health: ref.read(packageHealthProvider).value,
    dead: ref.read(deadPackagesProvider).value,
    resolution: ref.read(packageResolutionProvider).value,
  ).shareText(PackageStrings.packagesOf(p.basename(widget.projectPath)));

  /// Checks the packages and measures the disk usage again.
  void _refresh() {
    ref.read(packageUpdatesProvider.notifier).check();
    measureDiskUsage(ref);
  }

  /// The packages [lists] sorts: the dead ones, those to review, then
  /// those whose newer version something holds back, then those up to
  /// date.
  Widget _packages(PackageLists lists) {
    final PackageLists(:dead, toReview: review, :heldBack, :upToDate) = lists;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.large,
      children: [
        if (dead.isNotEmpty)
          SectionPanel(
            title: PackageStrings.deadPackages,
            icon: AppIcon.delete,
            count: dead.length,
            isExpanded: true,
            child: _byKind(dead, _review),
          ),
        // None: the card already says all is up to date
        if (review.isNotEmpty)
          SectionPanel(
            title: PackageStrings.toReview,
            icon: Icons.update,
            count: review.length,
            isExpanded: true,
            child: _byKind(review, _review),
          ),
        // Not counted, as waiting is fine, but open: the user should know
        // what holds each back, and may override it
        if (heldBack.isNotEmpty)
          SectionPanel(
            title: PackageStrings.heldBack,
            icon: Icons.lock_outline,
            count: heldBack.length,
            isExpanded: true,
            child: _byKind(heldBack, _review),
          ),
        if (upToDate.isNotEmpty)
          SectionPanel(
            title: PackageStrings.upToDate,
            icon: StatusTone.success.icon,
            count: upToDate.length,
            child: _byKind(upToDate, _review),
          ),
      ],
    );
  }

  /// The rows of [packages], built by [row], grouped by pubspec section:
  /// what the app ships with, then what only its development uses, each
  /// group under its heading, a group only for a section holding some; no
  /// heading when the packages are all dependencies, which goes without
  /// saying.
  Widget _byKind(
    List<PubOutdatedPackage> packages,
    Widget Function(PubOutdatedPackage package) row,
  ) {
    final groups = [
      (
        PackageStrings.dependencies,
        [
          for (final package in packages)
            if (!package.isDev) package,
        ],
      ),
      (
        PackageStrings.devDependencies,
        [
          for (final package in packages)
            if (package.isDev) package,
        ],
      ),
    ];
    if (groups.last.$2.isEmpty) {
      // Regular dependencies alone need no heading
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final package in packages) row(package)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.medium,
      children: [
        for (final (title, group) in groups)
          if (group.isNotEmpty)
            TitledGroup(
              title,
              children: [for (final package in group) row(package)],
            ),
      ],
    );
  }

  /// The row of [package], with its score, opening its review and, once
  /// open, offering its upgrade when a newer version resolves, else its
  /// override when something holds its latest version back.
  Widget _review(PubOutdatedPackage package) {
    final name = package.name;
    final isOpen = _open.contains(name);
    final current = package.current ?? '';
    final health = ref.read(packageHealthProvider).value?.of(name);
    final resolution =
        ref.read(packageResolutionProvider).value ?? PackageResolution.none;
    final holds = resolution.holds;
    final heldBy = holds.heldBy(name);
    final isDead = ref.read(deadPackagesProvider).value?.of(name) != null;
    return TreeBranch.toggled(
      name: name,
      isExpanded: isOpen,
      onToggle: () => setState(() => _open.toggle(name)),
      trailing: [
        if (package.needsAttention) StatusIndicator.tone(StatusTone.error),
        _version(switch (package) {
          PubOutdatedPackage(canUpgrade: true, :final resolvable) =>
            '$current → $resolvable',
          PubOutdatedPackage(hasUpdate: true, :final latest) =>
            '$current → $latest',
          _ => current,
        }),
        if (!package.canUpgrade && package.isLatestIncompatible)
          PackageChangelogView.incompatibleNote(
            context,
            heldBy == null
                ? PackageStrings.mayNotBeMutuallyCompatible
                : PackageStrings.heldBackBy(heldBy),
          ),
        // A pin the user set, which holds until removed
        if (holds.isOverridden(name))
          BadgeStatus.tone(StatusTone.neutral, text: PackageStrings.overridden),
        if (package.canUpgrade && package.isBreaking)
          BadgeStatus.tone(StatusTone.warning, text: PackageStrings.breaking),
        if (health != null && health.isScored)
          // Nothing to tell at full score: a check, the others stand out
          health.score == AppMetric.maxScore
              ? StatusIndicator.tone(StatusTone.success)
              : BadgeStatus.score(health.score),
      ],
      actions: [
        // Accepted once reviewed: offered while the review is open
        if (isOpen) ?_reviewedAction(package, resolution, isDead: isDead),
        if (isOpen &&
            !isDead &&
            (ref.watch(packageInlineOfferedProvider(name)).value ?? false))
          CompactTextButton(
            icon: Icons.call_merge,
            label: PackageStrings.inline,
            tooltip: PackageStrings.inlineTooltip(
              name,
              'lib/${DataKeys.thirdPartyFolder}/$name',
            ),
            onPressed: () => _inline(name),
          ),
        _pubDevButton(package),
      ],
      children: () => [TreeIndent(child: PackageChangelogView(package))],
    );
  }

  /// [version] as a row shows it, dimmed.
  Widget _version(String version) =>
      Text(version, style: AppTextStyle.secondary(context));

  /// The button opening [package]'s page on pub.dev.
  static Widget _pubDevButton(PubOutdatedPackage package) => OpenOnSiteButton(
    site: 'pub.dev',
    url: 'https://pub.dev/packages/${package.name}',
  );

  /// What [package]'s open review offers to accept it: Remove when it is
  /// dead ([isDead]), else Upgrade when a newer version resolves, else
  /// Override when something holds its latest back, each naming the
  /// packages that move with it ([resolution]); pressing it is the
  /// confirmation. Null when none applies.
  Widget? _reviewedAction(
    PubOutdatedPackage package,
    PackageResolution resolution, {
    required bool isDead,
  }) {
    final name = package.name;
    final updates = packageUpdatesProvider.notifier;
    if (isDead) {
      return CompactTextButton(
        icon: QuickFix.removeDeadPackages.icon,
        label: AppStrings.remove,
        tooltip: PackageStrings.removeFromPubspec(name),
        onPressed: () => _runOn(
          name,
          action: AppStrings.remove,
          step: PackageStrings.removingPackage(name),
          run: (_) => ref.read(updates).remove([name]),
        ),
      );
    }
    if (package.canUpgrade) {
      final cascade = resolution.upgradeOf(name);
      final to = cascade.withMoves('${package.resolvable}');
      return CompactTextButton(
        icon: QuickFix.upgradePackages.icon,
        label: PackageStrings.upgrade,
        tooltip: PackageStrings.raiseInPubspec(name, to),
        onPressed: () => _runOn(
          name,
          action: PackageStrings.upgrade,
          step: PackageStrings.raisingPackage(name, to),
          run: (_) => ref.read(updates).upgradeWith(package, cascade),
        ),
      );
    }
    if (!resolution.holds.canOverride(package)) return null;
    final cascade = resolution.overrideOf(name);
    final to = cascade.withMoves('${package.latest}');
    return CompactTextButton(
      icon: Icons.lock_open,
      label: PackageStrings.override,
      tooltip: PackageStrings.overrideTooltip(
        name,
        to,
        resolution.holds.overridesFile,
      ),
      onPressed: () => _runOn(
        name,
        action: PackageStrings.override,
        step: PackageStrings.overridingPackage(name, to),
        run: (_) => ref.read(updates).overrideLatest(package, cascade),
      ),
    );
  }

  /// Inlines the package [name]: copies the code the project uses from
  /// it into the project, then removes it; pressing Inline under its
  /// review is the confirmation.
  Future<void> _inline(String name) => _runOn(
    name,
    action: PackageStrings.inline,
    step: PackageStrings.planningCopyOf(name),
    run: (task) => ref.read(packageInlineControllerProvider).inline(name, task),
  );

  /// Runs [run], the [action] on the package [name], the app blocked
  /// meanwhile, at [step] first, then shows how it went in its dialog,
  /// closing the package's review once it succeeded.
  Future<void> _runOn(
    String name, {
    required String action,
    required String step,
    required Future<ActionOutcome?> Function(BlockingTask task) run,
  }) async {
    await BlockingTaskDialog.runToOutcome(
      context,
      title: PackageStrings.actionOn(action, name),
      step: step,
      run: run,
      onOutcome: (outcome) {
        if (outcome.tone == StatusTone.success && mounted) {
          setState(() => _open.remove(name));
        }
      },
    );
  }
}
