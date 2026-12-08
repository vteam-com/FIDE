import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widget_services/package_changelog_view.dart';
import 'package:fide/widget_services/quick_fix_prompts.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/blocking_task_dialog.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/open_url.dart';
import 'package:fide/widgets/page_header.dart';
import 'package:fide/widgets/page_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/quick_fix_icon.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel to review the open project's packages: the
/// ones to review first (a newer version published, or a security
/// advisory, retraction or discontinuation), each opening what its new
/// releases change, read from its changelog, then upgraded on its own by
/// its Upgrade once reviewed; then, closed, those whose newer version may
/// not be compatible with the other dependencies, which open on their
/// changes too; then the packages up to date; each list
/// split into the dependencies and the dev dependencies.
class PackagesPanel extends ConsumerStatefulWidget {
  /// Creates the review of the open project's packages.
  const PackagesPanel({super.key});

  /// The view's glyph, on its overview card too.
  static const IconData icon = Icons.inventory_2_outlined;

  /// The headline of [report]: how many packages to review, of how many.
  static String summaryOf(PubOutdated report) {
    final review = report.toReview.length;
    final declared = report.declared.length;
    return review == 0
        ? 'All ${declared.count('package')} up to date'
        : '${review.localized} of ${declared.count('package')} to review';
  }

  @override
  ConsumerState<PackagesPanel> createState() => _PackagesPanelState();
}

class _PackagesPanelState extends ConsumerState<PackagesPanel> {
  /// The packages whose review is open, by name.
  final Set<String> _open = {};

  @override
  Widget build(BuildContext context) {
    final projectPath = ref.watch(currentProjectPathProvider);
    if (projectPath == null) {
      return const EmptyState(message: 'Open a project to review its packages');
    }
    final updates = ref.watch(packageUpdatesProvider);
    final report = updates.value;
    final canUpgrade = report?.upgradable.isNotEmpty ?? false;
    return PageScrollView(
      children: [
        PageHeader(
          title: CenterView.packages.label,
          subTitle: report == null ? null : PackagesPanel.summaryOf(report),
          logo: const Icon(PackagesPanel.icon),
          actions: [
            // Every upgradable package at once, as the CocoaPods issue
            // offers it, confirmed alike
            if (canUpgrade)
              CompactTextButton(
                icon: QuickFix.upgradePackages.icon,
                label: QuickFix.upgradePackages.label,
                tooltip:
                    'Raise every constraint to its latest resolvable '
                    'version',
                onPressed: updates.isLoading
                    ? null
                    : () =>
                          applyQuickFix(context, ref, QuickFix.upgradePackages),
              ),
            CompactIconButton(
              icon: FileAction.open.icon,
              tooltip: 'Open pubspec.yaml',
              onPressed: () => FileAction.open.run(
                context,
                ref,
                ProjectPaths(projectPath).pubspec,
              ),
            ),
            RefreshButton(
              busy: updates.isLoading,
              onPressed: ref.read(packageUpdatesProvider.notifier).check,
            ),
            const CenterViewCloseButton(),
          ],
        ),
        // The refresh button's ring shows the check running
        ProjectAnalysisView(
          analysis: updates,
          isRinged: true,
          loadingMessage: 'Checking pub.dev for newer versions…',
          errorPrefix: 'Could not check the packages',
          builder: (report) => report == null
              ? const EmptyLabel('No packages')
              : _packages(report),
        ),
      ],
    );
  }

  /// The packages of [report] to review, then those whose newer version
  /// may not be compatible with the others yet, then those up to date; the
  /// packages not on pub.dev, such as the Flutter SDK's, left out.
  Widget _packages(PubOutdated report) {
    final metrics = ref.watch(projectMetricsProvider);
    final versions = {...metrics.dependencies, ...metrics.devDependencies};
    bool isHosted(PubOutdatedPackage package) =>
        versions[package.name]?.isHosted ?? true;
    final review = report.toReview.where(isHosted).toList();
    final incompatible = report.incompatible.where(isHosted).toList();
    final listed = {
      for (final package in [...review, ...incompatible]) package.name,
    };
    final upToDate = [
      for (final package in report.declared)
        if (isHosted(package) && !listed.contains(package.name)) package,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.large,
      children: [
        SectionPanel(
          title: 'To Review',
          icon: Icons.update,
          count: review.length,
          isExpanded: true,
          child: review.isEmpty
              ? const EmptyLabel('Every package is up to date')
              : _byKind(review, _review),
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
            child: _byKind(upToDate, _upToDate),
          ),
      ],
    );
  }

  /// The rows of [packages], built by [row], in a box per pubspec section:
  /// what the app ships with, then what only its development uses; a box
  /// only for a section holding some.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.medium,
      children: [
        for (final (title, group) in groups)
          if (group.isNotEmpty)
            SectionPanel(
              title: title,
              count: group.length,
              isExpanded: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final package in group) row(package)],
              ),
            ),
      ],
    );
  }

  /// The row of [package], up to date, opening its pub.dev page.
  Widget _upToDate(PubOutdatedPackage package) => TreeRow(
    icon: const Icon(PackagesPanel.icon, size: AppIconSize.small),
    name: package.name,
    nameStyle: AppTextStyle.code,
    trailing: [_version(package.current ?? '')],
    actions: [_pubDevButton(package)],
  );

  /// The row of [package], opening what its new releases change and, once
  /// open, offering its upgrade.
  Widget _review(PubOutdatedPackage package) {
    final name = package.name;
    final isOpen = _open.contains(name);
    final current = package.current ?? '';
    return TreeBranch.toggled(
      name: name,
      isExpanded: isOpen,
      onToggle: () =>
          setState(() => isOpen ? _open.remove(name) : _open.add(name)),
      trailing: [
        if (package.needsAttention) StatusIndicator.tone(StatusTone.error),
        _version(switch (package) {
          PubOutdatedPackage(canUpgrade: true, :final resolvable) =>
            '$current → $resolvable',
          PubOutdatedPackage(:final latest) => '$current → $latest',
        }),
        if (!package.canUpgrade && package.isLatestIncompatible)
          PackageChangelogView.incompatibleNote(
            context,
            AppStrings.mayNotBeMutuallyCompatible,
          ),
        if (package.canUpgrade && package.isBreaking)
          BadgeStatus.tone(StatusTone.warning, text: 'Breaking'),
      ],
      actions: [
        // Accepted once reviewed: offered while the review is open
        if (isOpen && package.canUpgrade)
          CompactTextButton(
            icon: QuickFix.upgradePackages.icon,
            label: 'Upgrade',
            tooltip: 'Raise $name to ${package.resolvable} in pubspec.yaml',
            onPressed: () => _upgrade(package),
          ),
        _pubDevButton(package),
      ],
      children: [PackageChangelogView(package)],
    );
  }

  /// [version] as a row shows it, dimmed.
  Widget _version(String version) =>
      Text(version, style: AppTextStyle.secondary(context));

  /// The button opening [package]'s page on pub.dev.
  Widget _pubDevButton(PubOutdatedPackage package) => CompactIconButton(
    icon: Icons.open_in_new,
    tooltip: 'Open on pub.dev',
    onPressed: () =>
        openUrl(context, 'https://pub.dev/packages/${package.name}'),
  );

  /// Upgrades [package] to its resolvable version, the app blocked
  /// meanwhile, then tells how it went; pressing Upgrade under its review
  /// is the confirmation.
  Future<void> _upgrade(PubOutdatedPackage package) async {
    final outcome = await BlockingTaskDialog.run<ActionOutcome?>(
      context,
      title: 'Upgrade ${package.name}',
      step:
          'Raising ${package.name} to ${package.resolvable} and running '
          'flutter pub get…',
      run: (_) => ref.read(packageUpdatesProvider.notifier).upgrade([package]),
    );
    if (outcome == null || !mounted) return;
    if (outcome.tone == StatusTone.success) {
      setState(() => _open.remove(package.name));
    }
    MessageBox.showOutcome(context, outcome);
  }
}
