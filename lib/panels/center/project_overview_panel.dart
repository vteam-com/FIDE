import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/cocoa_pods_migration.dart';
import 'package:fide/models/color_contrast_issues.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/panels/center/accessibility_panel.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/strings_view_notifier.dart';
import 'package:fide/providers/test_view_notifier.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widget_services/coverage_card.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/packages_card.dart';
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
import 'package:fide/widgets/review_button.dart';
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
    // A project loading shows centered, as in the side panels
    if (ref.watch(projectLoadingProvider)) return const NoProjectPlaceholder();
    final analysis = ref.watch(projectOverviewProvider);
    // The project's identity, read from its pubspec and icon, shows while
    // the first analysis runs
    final isFirstAnalysis = analysis.value == null && !analysis.hasError;
    final hasProject = ref.watch(currentProjectPathProvider) != null;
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

  /// The project's header over a busy bar, while its first analysis runs.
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
      icon: CenterView.accessibility.icon,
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
              ? '${judged.count(AppStrings.elementNoun)} judged, all at WCAG AA'
              : '${judged.count(AppStrings.elementNoun)} judged, '
                    '${failing.localized} below WCAG AA',
          '${report.colors.length.count(AppStrings.colorNoun)} used',
          switch (schemes) {
            [final only] => '${AccessibilityPanel.themeLabel(only)} only',
            _ => 'Light and dark themes',
          },
        ],
      ],
      action: _reviewView(ref, CenterView.accessibility),
    );
  }

  /// How many app icon problems the platforms have, opening the App Icons
  /// view to review and fix them.
  Widget _appIconsCard(WidgetRef ref) {
    final review = ref.watch(appIconReviewProvider).value;
    final issues = review?.issues;
    final platforms = review?.brokenPlatformLabels ?? const <String>{};
    return StatCard(
      icon: CenterView.appIcons.icon,
      title: 'App icons',
      value: issues == null
          ? StatCard.text('…')
          : issues.isEmpty
          ? StatusIndicator.tone(StatusTone.success, label: 'All good')
          : StatusIndicator.tone(
              StatusTone.warning,
              label: issues.length.count(AppStrings.problemNoun),
            ),
      details: [if (platforms.isNotEmpty) 'On ${platforms.join(', ')}'],
      action: _reviewView(ref, CenterView.appIcons),
    );
  }

  /// How fCheck layers the project's files, opening the Architecture view
  /// to explore their imports.
  Widget _architectureCard(WidgetRef ref, ProjectOverview overview) {
    final code = overview.code;
    final violations = code.layersIssues.length;
    return StatCard(
      icon: CenterView.architecture.icon,
      title: AppStrings.architecture,
      value: StatCard.text(code.layersCount.count(AppStrings.layerNoun)),
      details: [
        '${code.dependencyGraph.length.count(AppStrings.fileNoun)}, '
            '${code.layersEdgeCount.count(AppStrings.importNoun)}',
        violations == 0
            ? 'No layering problems'
            : violations.count('layering problem'),
      ],
      action: _reviewView(ref, CenterView.architecture),
    );
  }

  /// The project's translations, or how to start them, opening the
  /// Strings tab's Localization view to review them.
  Widget _localizationCard(WidgetRef ref, ProjectOverview overview) {
    final languages = overview.languages;
    final missing = overview.missingTranslations;
    return StatCard(
      icon: StringsView.localization.icon,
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
          languages.length.count('language'),
          overview.translations.length.count(AppStrings.stringNoun),
          missing == 0
              ? 'All translated'
              : missing.count('missing translation'),
        ],
      ],
      rows: IssueRow.all(overview.code.stringIssues),
      action: ReviewButton(
        icon: StringsView.localization.icon,
        onPressed: () => _showLocalization(ref),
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
              message: AppStrings.platformLabel(
                platform.displayName,
                configured: platforms.contains(platform),
              ),
              child: PlatformIcon(
                platform: platform,
                size: AppIconSize.large,
                isSupported: platforms.contains(platform),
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

  /// The Review button of a card summing up center [view], opening it.
  static Widget _reviewView(WidgetRef ref, CenterView view) => ReviewButton(
    icon: view.icon,
    onPressed: () => showCenterView(ref.read, view),
  );

  /// Shows the right panel's Strings tab on its Localization view.
  static void _showLocalization(WidgetRef ref) {
    unawaited(
      ref.read(stringsViewProvider.notifier).select(StringsView.localization),
    );
    showRightPanelTab(ref.read, RightPanelTab.strings);
  }

  /// Shows the left panel's Test tab on its Coverage view.
  static void _showCoverage(WidgetRef ref) {
    ref.read(testViewProvider.notifier).select(TestView.coverage);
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
              value: StatCard.text(
                code.totalLinesOfCode.count(AppStrings.lineNoun),
              ),
              details: [
                [
                  code.totalFolders.count(AppStrings.folderNoun),
                  code.totalFiles.count(AppStrings.fileNoun),
                ].join(AppStrings.factSeparator),
                code.totalDartFiles.count('Dart file'),
                [
                  code.codeSizeClassArtifacts.length.count(
                    AppStrings.classNoun,
                    plural: AppStrings.classesNoun,
                  ),
                  code.totalFunctionCount.count('function'),
                ].join(AppStrings.factSeparator),
                '${code.totalCommentLines.count('comment line')} '
                    '(${(code.commentRatio * AppMetric.percent).round()}%)',
              ],
            ),
            PackagesCard(
              action: ReviewButton(
                icon: LeftPanelTab.packages.icon,
                onPressed: () =>
                    showLeftPanelTab(ref.read, LeftPanelTab.packages),
              ),
            ),
            _platformsCard(overview),
            StatCard(
              icon: Icons.science_outlined,
              title: 'Tests',
              value: StatCard.text(code.testCaseCount.localized),
              details: code.hasTests
                  ? [
                      code.testDartFilesCount.count('test file'),
                      '${code.testConsumedFilesCount.localized} of '
                          '${code.totalDartFiles.count(AppStrings.fileNoun)} '
                          'reached',
                      'Reachable from tests: ${overview.testReachPercent}%',
                    ]
                  : ['No tests yet'],
            ),
            if (ref.watch(coverageProvider).value case final coverage?)
              CoverageCard(
                coverage,
                action: ReviewButton(
                  icon: TestView.coverage.icon,
                  onPressed: () => _showCoverage(ref),
                ),
              ),
            _localizationCard(ref, overview),
            _appIconsCard(ref),
            _architectureCard(ref, overview),
            _accessibilityCard(ref),
          ],
        ),
      ],
    );
  }
}
