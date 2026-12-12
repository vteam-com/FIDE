import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/dialogs/quick_fix_prompts.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_inline_controller.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/widget_services/package_changelog_view.dart';
import 'package:fide/widget_services/packages_card.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/open_in_fide_button.dart';
import 'package:fide/widgets/open_on_site_button.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/quick_fix_icon.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/titled_group.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_indent.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The left panel's Packages tab: described by the [PackagesCard]'s
/// lines, as the overview's card shows them, then the dead packages,
/// nothing of the project using them, each removed by its Remove once its
/// review is open, then the packages to review (a newer version
/// published, or a security advisory, retraction or discontinuation),
/// each opening its review: its health and what its new releases change,
/// read from its changelog, then upgraded on its own by its Upgrade once
/// reviewed; then, closed, those whose newer version may not be
/// compatible with the other dependencies; then the packages up to date;
/// each list split into the dependencies and the dev dependencies, each
/// package showing its score and opening its review.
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
  /// The packages whose review is open, by name.
  final Set<String> _open = {};

  @override
  Widget build(BuildContext context) {
    final projectPath = widget.projectPath;
    final updates = ref.watch(packageUpdatesProvider);
    // Watched, so the rows show the scores once read
    ref.watch(packageHealthProvider);
    final checking = ref.watch(packagesBusyProvider);
    final canUpgrade = updates.value?.upgradable.isNotEmpty ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HeaderBar(
          child: Row(
            children: [
              Text(LeftPanelTab.packages.label, style: AppTextStyle.title),
              OpenInFideButton(path: ProjectPaths(projectPath).pubspec),
              const Spacer(),
              // Every upgradable package at once, as the issues offer it,
              // confirmed alike; only while one can be
              if (canUpgrade)
                CompactTextButton(
                  label: 'Upgrade All',
                  tooltip:
                      'Raise every constraint to its latest resolvable '
                      'version',
                  onPressed: checking
                      ? null
                      : () => applyQuickFix(
                          context,
                          ref,
                          QuickFix.upgradePackages,
                        ),
                ),
              // The tab's ring shows the check: only disabled meanwhile
              RefreshButton(
                onPressed: checking
                    ? null
                    : ref.read(packageUpdatesProvider.notifier).check,
              ),
            ],
          ),
        ),
        Expanded(
          child: ProjectAnalysisView(
            analysis: updates,
            isRinged: true,
            loadingMessage: 'Checking pub.dev for newer versions…',
            failedAction: 'check the packages',
            builder: (report) => PanelScrollView(
              children: [
                const PackagesCard(isDescription: true),
                if (report != null) _packages(report),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The packages of [report] to review, then those whose newer version
  /// may not be compatible with the others yet, then those up to date; the
  /// packages not on pub.dev, such as the Flutter SDK's, left out.
  Widget _packages(PubOutdated report) {
    final metrics = ref.watch(projectMetricsProvider);
    bool isHosted(PubOutdatedPackage package) =>
        metrics.isHostedPackage(package.name);
    final deadReport = ref.watch(deadPackagesProvider).value;
    bool isDead(PubOutdatedPackage package) =>
        deadReport?.of(package.name) != null;
    // Removing a dead package beats reviewing it: listed there alone
    final dead = report.declared.where(isDead).toList();
    bool isLive(PubOutdatedPackage package) =>
        isHosted(package) && !isDead(package);
    final review = report.toReview.where(isLive).toList();
    final incompatible = report.incompatible.where(isLive).toList();
    final listed = {
      for (final package in [...dead, ...review, ...incompatible]) package.name,
    };
    final upToDate = [
      for (final package in report.declared)
        if (isHosted(package) && !listed.contains(package.name)) package,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.large,
      children: [
        if (dead.isNotEmpty)
          SectionPanel(
            title: 'Dead Packages',
            icon: AppIcon.delete,
            count: dead.length,
            isExpanded: true,
            child: _byKind(dead, _review),
          ),
        // None: the card already says all is up to date
        if (review.isNotEmpty)
          SectionPanel(
            title: 'To Review',
            icon: Icons.update,
            count: review.length,
            isExpanded: true,
            child: _byKind(review, _review),
          ),
        // Nothing to act on until the other dependencies move: closed
        if (incompatible.isNotEmpty)
          SectionPanel(
            title: 'Not Yet Compatible',
            icon: Icons.schedule,
            count: incompatible.length,
            child: _byKind(incompatible, _review),
          ),
        if (upToDate.isNotEmpty)
          SectionPanel(
            title: 'Up to Date',
            icon: Icons.check_circle_outline,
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
        'Dependencies',
        [
          for (final p in packages)
            if (!p.isDev) p,
        ],
      ),
      (
        'Dev Dependencies',
        [
          for (final p in packages)
            if (p.isDev) p,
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
  /// open, offering its upgrade when a newer version resolves.
  Widget _review(PubOutdatedPackage package) {
    final name = package.name;
    final isOpen = _open.contains(name);
    final current = package.current ?? '';
    final health = ref.read(packageHealthProvider).value?.of(name);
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
            AppStrings.mayNotBeMutuallyCompatible,
          ),
        if (package.canUpgrade && package.isBreaking)
          BadgeStatus.tone(StatusTone.warning, text: 'Breaking'),
        if (health != null && health.isScored)
          // Nothing to tell at full score: a check, the others stand out
          health.score == AppMetric.maxScore
              ? StatusIndicator.tone(StatusTone.success)
              : BadgeStatus.score(health.score),
      ],
      actions: [
        // Accepted once reviewed: offered while the review is open
        if (isOpen && isDead)
          CompactTextButton(
            icon: QuickFix.removeDeadPackages.icon,
            label: 'Remove',
            tooltip: 'Remove $name from pubspec.yaml',
            onPressed: () => _remove(name),
          )
        else if (isOpen && package.canUpgrade)
          CompactTextButton(
            icon: QuickFix.upgradePackages.icon,
            label: 'Upgrade',
            tooltip: 'Raise $name to ${package.resolvable} in pubspec.yaml',
            onPressed: () => _upgrade(package),
          ),
        if (isOpen &&
            !isDead &&
            (ref.watch(packageInlineOfferedProvider(name)).value ?? false))
          CompactTextButton(
            icon: Icons.call_merge,
            label: 'Inline',
            tooltip:
                'Copy the code the project uses from $name into '
                'lib/${DataKeys.thirdPartyFolder}/$name, with its license, '
                'then remove the package',
            onPressed: () => _inline(name),
          ),
        _pubDevButton(package),
      ],
      children: [TreeIndent(child: PackageChangelogView(package))],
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

  /// Removes the dead package [name] from pubspec.yaml; pressing Remove
  /// under its review is the confirmation.
  Future<void> _remove(String name) => _runOn(
    name,
    action: 'Remove',
    step: 'Removing $name and running flutter pub get…',
    run: (_) => ref.read(packageUpdatesProvider.notifier).remove([name]),
  );

  /// Inlines the package [name]: copies the code the project uses from
  /// it into the project, then removes it; pressing Inline under its
  /// review is the confirmation.
  Future<void> _inline(String name) => _runOn(
    name,
    action: 'Inline',
    step: 'Planning the copy of $name…',
    run: (task) => ref.read(packageInlineControllerProvider).inline(name, task),
  );

  /// Upgrades [package] to its resolvable version; pressing Upgrade under
  /// its review is the confirmation.
  Future<void> _upgrade(PubOutdatedPackage package) => _runOn(
    package.name,
    action: 'Upgrade',
    step:
        'Raising ${package.name} to ${package.resolvable} and running '
        'flutter pub get…',
    run: (_) => ref.read(packageUpdatesProvider.notifier).upgrade([package]),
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
      title: '$action $name',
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
