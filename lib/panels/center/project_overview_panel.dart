import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/cocoa_pods_migration.dart';
import 'package:fide/models/color_contrast_issues.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/panels/center/accessibility_panel.dart';
import 'package:fide/panels/center/packages_panel.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widget_services/coverage_card.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/project_header.dart';
import 'package:fide/widget_services/project_quality_card.dart';
import 'package:fide/widget_services/spelling_card.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/card_grid.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/locale_badges.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/page_scroll_view.dart';
import 'package:fide/widgets/platform_icon.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:fide/widgets/stat_card.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel when no file is open, or over open files as
/// [CenterView.overview]: the current project's [ProjectHeader], quality
/// (fCheck's score less what `dart analyze`, the color contrast analyzer
/// and the packages at risk find, over the issues of those and the health
/// checks), code
/// size, packages with the updates to review, supported platforms with
/// the packages still on CocoaPods, tests,
/// coverage, translations, app icons, architecture and accessibility.
class ProjectOverviewPanel extends ConsumerWidget {
  /// Creates the overview of the current project.
  const ProjectOverviewPanel({super.key});

  /// Whether the overview draws straight on the workspace gradient, its
  /// cards floating there: all but its analysis failure, whose error
  /// color reads at WCAG AA only on the panel surface.
  static bool isClear(WidgetRef ref) =>
      !ref.watch(projectOverviewProvider).hasError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analysis = ref.watch(projectOverviewProvider);
    // The project's identity shows at once, named after its folder while it
    // loads, then read from its pubspec and icon while the first analysis
    // runs
    final isFirstAnalysis = analysis.value == null && !analysis.hasError;
    final hasProject =
        ref.watch(currentProjectPathProvider) != null ||
        ref.watch(projectLoadingProvider);
    if (isFirstAnalysis && hasProject) {
      return _analyzing(ref);
    }
    return ProjectAnalysisView(
      analysis: analysis,
      builder: (overview) => overview == null
          ? const NoProjectPlaceholder()
          : _overview(ref, overview),
    );
  }

  /// The project's header over a busy bar, while it loads and its first
  /// analysis runs.
  Widget _analyzing(WidgetRef ref) {
    return PageScrollView(children: [_header(ref), const LoadingIndicator()]);
  }

  /// The project's identity, with a close button over open files.
  Widget _header(WidgetRef ref) {
    return ProjectHeader(
      actions: [
        // Shown over open files: closing returns to them
        if (ref.watch(centerViewProvider) == CenterView.overview)
          const CenterViewCloseButton(),
      ],
    );
  }

  /// How many of the project's texts, icons and color scheme pairs read at
  /// WCAG 2 level AA, its colors and themes, opening the Accessibility
  /// view to review them.
  Widget _accessibilityCard(WidgetRef ref) {
    final projectPath = ref.watch(currentProjectPathProvider);
    final report = ref.watch(colorContrastProvider).value;
    final judged = report?.checks.length ?? 0;
    final failing = report?.findings.length ?? 0;
    final schemes = report?.schemes ?? const [];
    return StatCard(
      icon: AccessibilityPanel.icon,
      title: CenterView.accessibility.label,
      value: switch (report) {
        null => StatCard.text('…'),
        _ when judged == 0 => StatCard.text(AppStrings.notJudged),
        final report => BadgeStatus.score(report.score, large: true),
      },
      rows: IssueRow.all([
        if (projectPath != null) ?report?.issue(projectPath),
      ]),
      details: [
        if (report != null) ...[
          failing == 0
              ? '${judged.count('element')} judged, all at WCAG AA'
              : '${judged.count('element')} judged, '
                    '${failing.localized} below WCAG AA',
          '${report.colors.length.count('color')} used',
          switch (schemes) {
            [final only] => '${AccessibilityPanel.themeLabel(only)} only',
            _ => 'Light and dark themes',
          },
        ],
      ],
      action: SecondaryButton(
        icon: AccessibilityPanel.icon,
        label: AppStrings.review,
        onPressed: () => showCenterView(ref, CenterView.accessibility),
      ),
    );
  }

  /// How many app icon problems the platforms have, opening the App Icons
  /// view to review and fix them.
  Widget _appIconsCard(WidgetRef ref) {
    final review = ref.watch(appIconReviewProvider).value;
    final issues = review?.issues;
    final platforms = review?.brokenPlatformLabels ?? const <String>{};
    return StatCard(
      icon: Icons.apps,
      title: 'App icons',
      value: issues == null
          ? StatCard.text('…')
          : issues.isEmpty
          ? StatusIndicator.tone(StatusTone.success, label: 'All good')
          : StatusIndicator.tone(
              StatusTone.warning,
              label: issues.length.count('problem'),
            ),
      details: [if (platforms.isNotEmpty) 'On ${platforms.join(', ')}'],
      action: SecondaryButton(
        // The App Icons view's own glyph, which it opens
        icon: Icons.apps,
        label: AppStrings.review,
        onPressed: () => showCenterView(ref, CenterView.appIcons),
      ),
    );
  }

  /// How fCheck layers the project's files, opening the Architecture view
  /// to explore their imports.
  Widget _architectureCard(WidgetRef ref, ProjectOverview overview) {
    final code = overview.code;
    final violations = code.layersIssues.length;
    return StatCard(
      icon: Icons.account_tree_outlined,
      title: AppStrings.architecture,
      value: StatCard.text(code.layersCount.count(AppStrings.layer)),
      details: [
        '${code.dependencyGraph.length.count('file')}, '
            '${code.layersEdgeCount.count('import')}',
        violations == 0
            ? 'No layering problems'
            : violations.count('layering problem'),
      ],
      action: SecondaryButton(
        icon: Icons.travel_explore,
        label: 'Explore',
        onPressed: () => showCenterView(ref, CenterView.architecture),
      ),
    );
  }

  /// The project's translations, or how to start them.
  Widget _localizationCard(ProjectOverview overview) {
    final languages = overview.languages;
    final missing = overview.missingTranslations;
    return StatCard(
      icon: Icons.translate,
      title: AppStrings.localization,
      value: languages.isEmpty
          ? StatCard.text('Off')
          : LocaleBadges(
              locales: languages,
              defaultLocale: overview.templateLocale,
            ),
      details: [
        if (languages.isEmpty)
          'No ARB files in lib/l10n'
        else ...[
          '${languages.length.localized} languages',
          '${overview.translations.length.localized} strings',
          missing == 0
              ? 'All translated'
              : '${missing.localized} missing translations',
        ],
      ],
      rows: IssueRow.all(overview.code.stringIssues),
    );
  }

  /// How many packages the project declares and, checked on pub.dev as
  /// the project opens, how many to review, opening the Packages view to
  /// review and upgrade them: the soft alert of package updates.
  Widget _packagesCard(WidgetRef ref, ProjectOverview overview) {
    final code = overview.code;
    final updates = ref.watch(packageUpdatesProvider);
    final review = updates.value?.toReview;
    final incompatible = updates.value?.incompatible.length ?? 0;
    final urgent = review?.where((package) => package.needsAttention).length;
    return StatCard(
      icon: PackagesPanel.icon,
      title: CenterView.packages.label,
      value: StatCard.text(
        (code.dependencyCount + code.devDependencyCount).localized,
      ),
      rows: [
        switch ((review, urgent)) {
          (final review?, final urgent?) when review.isNotEmpty =>
            StatusIndicator.tone(
              urgent > 0 ? StatusTone.error : StatusTone.warning,
              label: '${review.length.count('package')} to review',
            ),
          (_?, _) => StatusIndicator.tone(
            StatusTone.success,
            label: 'All up to date',
          ),
          _ when updates.hasError => StatusIndicator.tone(
            StatusTone.info,
            label: 'Could not check for updates',
          ),
          _ => StatusIndicator.tone(
            StatusTone.info,
            label: 'Checking for updates…',
          ),
        },
      ],
      details: [
        '${code.dependencyCount.localized} dependencies',
        '${code.devDependencyCount.localized} dev dependencies',
        // Told, not counted: nothing to do until the others move
        if (incompatible > 0)
          '${incompatible.count('newer version')} '
              '${AppStrings.mayNotBeMutuallyCompatible}',
      ],
      action: SecondaryButton(
        icon: PackagesPanel.icon,
        label: AppStrings.review,
        onPressed: () => showCenterView(ref, CenterView.packages),
      ),
    );
  }

  /// Every platform's icon, the project's own ones highlighted; with iOS
  /// or macOS among them, how far their apps are from Swift Package
  /// Manager only: the packages and pods still needing CocoaPods, or
  /// removing it once nothing does.
  Widget _platformsCard(ProjectOverview overview) {
    final platforms = overview.platforms;
    final missing = FlutterPlatform.values.where(
      (platform) => !platforms.contains(platform),
    );
    // CocoaPods only matters to the Apple apps
    final cocoaPods = platforms.any((platform) => platform.isApple)
        ? overview.cocoaPods
        : null;
    final podPlatforms = cocoaPods?.podPlatforms ?? const {};
    return StatCard(
      icon: Icons.devices_outlined,
      title: 'Supported platforms',
      value: Wrap(
        spacing: AppSpacing.large,
        runSpacing: AppSpacing.medium,
        children: [
          for (final platform in FlutterPlatform.values)
            Tooltip(
              message: platforms.contains(platform)
                  ? platform.displayName
                  : '${platform.displayName} (not configured)',
              child: PlatformIcon(
                platform: platform,
                size: AppIconSize.large,
                isSupported: platforms.contains(platform),
                isSelected: platforms.contains(platform),
              ),
            ),
        ],
      ),
      rows: [
        if (cocoaPods != null) ...[
          _cocoaPodsStatus(cocoaPods),
          ...IssueRow.all(cocoaPods.issues),
        ],
      ],
      details: [
        '${platforms.length.localized} of '
            '${FlutterPlatform.values.length.localized} platforms',
        if (missing.isNotEmpty)
          'Not configured: ${missing.map((p) => p.displayName).join(', ')}',
        if (podPlatforms.isNotEmpty)
          'Podfile in ${podPlatforms.map((platform) => platform.displayName).join(', ')}'
        else if (cocoaPods?.isDone ?? false)
          'Every plugin uses Swift Package Manager',
      ],
    );
  }

  /// Whether the Apple apps of [migration] are off CocoaPods, can drop
  /// it, or still need it.
  static Widget _cocoaPodsStatus(CocoaPodsMigration migration) =>
      migration.isDone
      ? StatusIndicator.tone(StatusTone.success, label: 'No CocoaPods')
      : StatusIndicator.tone(
          StatusTone.warning,
          label: migration.canRemove
              ? 'CocoaPods can go'
              : AppStrings.stillOnCocoapods,
        );

  /// Shows the left panel's Test tab on its Coverage view.
  static void _showCoverage(WidgetRef ref) {
    ref.read(testViewProvider.notifier).state = TestView.coverage;
    showLeftPanelTab(ref.read, LeftPanelTab.test);
  }

  /// The header and one card per measure.
  Widget _overview(WidgetRef ref, ProjectOverview overview) {
    final code = overview.code;

    return PageScrollView(
      children: [
        _header(ref),
        CardGrid(
          children: [
            if (ref.watch(projectQualityProvider) case final quality?)
              ProjectQualityCard(quality),
            if (ref.watch(spellingProvider).value case final spelling?)
              SpellingCard(spelling),
            StatCard(
              icon: Icons.code,
              title: 'Sources',
              value: StatCard.text('${code.totalLinesOfCode.localized} lines'),
              details: [
                '${code.totalFolders.localized} folders, ${code.totalFiles.localized} files',
                '${code.totalDartFiles.localized} Dart files',
                '${code.codeSizeClassArtifacts.length.localized} classes, '
                    '${code.totalFunctionCount.localized} functions',
                '${code.totalCommentLines.localized} comment lines '
                    '(${(code.commentRatio * AppMetric.percent).round()}%)',
              ],
            ),
            _packagesCard(ref, overview),
            _platformsCard(overview),
            StatCard(
              icon: Icons.science_outlined,
              title: 'Tests',
              value: StatCard.text(code.testCaseCount.localized),
              details: code.hasTests
                  ? [
                      '${code.testDartFilesCount.localized} test files',
                      '${code.testConsumedFilesCount.localized} of '
                          '${code.totalDartFiles.localized} files reached',
                      'Reachable from tests: ${overview.testReachPercent}%',
                    ]
                  : ['No tests yet'],
            ),
            if (ref.watch(coverageProvider).value case final coverage?)
              CoverageCard(
                coverage,
                action: SecondaryButton(
                  icon: TestView.coverage.icon,
                  label: AppStrings.review,
                  onPressed: () => _showCoverage(ref),
                ),
              ),
            _localizationCard(overview),
            _appIconsCard(ref),
            _architectureCard(ref, overview),
            _accessibilityCard(ref),
          ],
        ),
      ],
    );
  }
}
