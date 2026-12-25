import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/color_contrast_issues.dart';
import 'package:fide/models/color_contrast_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/wcag_color.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/widget_services/center_page_header.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/card_grid.dart';
import 'package:fide/widgets/color_sample.dart';
import 'package:fide/widgets/detail_row.dart';
import 'package:fide/widgets/detail_section.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/page_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel to review how accessible the open project's
/// colors are: how many of its texts, icons and color scheme pairs read
/// at WCAG 2 level AA, the color scheme of each theme its app renders,
/// and every color its code writes, the most used first.
class AccessibilityPanel extends ConsumerWidget {
  /// Creates the review of the colors of the project at [projectPath].
  const AccessibilityPanel({super.key, required this.projectPath});

  /// The open project's root.
  final String projectPath;

  /// The roles shown for each color scheme: the fills text is drawn on
  /// most, each followed by its on-color, then the outline.
  static const List<String> _shownRoles = [
    'primary',
    'onPrimary',
    'primaryContainer',
    'onPrimaryContainer',
    'secondary',
    'onSecondary',
    'tertiary',
    'onTertiary',
    'error',
    'onError',
    'surface',
    'onSurface',
    'onSurfaceVariant',
    'surfaceContainerHighest',
    'inverseSurface',
    'onInverseSurface',
    'outline',
  ];

  /// The contrast ranges the judged elements are counted in, the highest
  /// first: each one's least ratio and name.
  static const List<(double, String)> _ratioRanges = [
    (WcagColor.enhancedTextContrast, QualityStrings.contrastAaa),
    (WcagColor.minTextContrast, QualityStrings.contrastAa),
    (WcagColor.minLargeContrast, QualityStrings.contrastLarge),
    (0, QualityStrings.contrastUnder),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analysis = ref.watch(colorContrastProvider);
    return ProjectAnalysisView(
      analysis: analysis,
      loadingMessage: QualityStrings.readingTheColorsOfLib,
      builder: (report) => report == null
          ? const NoProjectPlaceholder()
          : PageScrollView(
              children: [
                CenterPageHeader(
                  CenterView.accessibility,
                  analysis: colorContrastProvider,
                  subTitle: summaryOf(report),
                ),
                CardGrid(
                  children: [
                    _contrastCard(report),
                    for (final scheme in report.schemes) _schemeCard(scheme),
                  ],
                ),
                _colorsCard(report),
              ],
            ),
    );
  }

  /// How many elements of [report] read at WCAG 2 level AA, the elements
  /// by kind and by contrast range, and the issue listing those that fall
  /// short, its findings under [projectPath].
  Widget _contrastCard(ColorContrastReport report) {
    final checks = report.checks;
    // Each element counts in the highest range it reaches; the last
    // range takes any ratio
    final perRange = List.filled(_ratioRanges.length, 0);
    for (final check in checks) {
      perRange[_ratioRanges.indexWhere((range) => check.ratio >= range.$1)]++;
    }
    return ActionCard(
      icon: Icons.contrast,
      title: QualityStrings.contrast,
      description: QualityStrings.contrastRule,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.large,
        children: [
          DetailSection(QualityStrings.elementsJudged, [
            for (final element in ColorContrastElement.values)
              if (report.of(element) case final judged when judged.isNotEmpty)
                DetailRow(
                  element.label,
                  QualityStrings.whereCountOfJudgedCountRead(
                    judged.where((check) => check.passes).length.localized,
                    judged.length.localized,
                  ),
                ),
            if (report.unjudged > 0)
              DetailRow(
                QualityStrings.notJudged,
                report.unjudged.count(AppStrings.elementNoun),
              ),
          ]),
          if (checks.isNotEmpty)
            DetailSection(QualityStrings.contrastRatios, [
              for (final (index, (_, name)) in _ratioRanges.indexed)
                DetailRow(name, perRange[index].count(AppStrings.elementNoun)),
            ]),
          ...IssueRow.all([?report.issue(projectPath)]),
        ],
      ),
    );
  }

  /// Every color the code of [report] writes, the most used first, with
  /// its color in each theme the app renders and the names it is written
  /// as.
  Widget _colorsCard(ColorContrastReport report) {
    final colors = report.colors;
    final themes = report.schemes;
    final uses = colors.fold(0, (sum, color) => sum + color.count);
    return ActionCard(
      icon: Icons.format_color_fill,
      title: AppStrings.colorsUsed,
      description: colors.isEmpty
          ? QualityStrings.theCodeOfLibWrites
          : QualityStrings.theCodeOfLibWritesColors(
              colors.length.count(AppStrings.colorNoun),
              uses.count(AppStrings.timeNoun),
            ),
      child: DetailSection(QualityStrings.mostUsedFirst, [
        for (final color in colors)
          DetailRow(
            color.colors.first.hex,
            color.names.entries
                .map((name) => '${name.key} ×${name.value.localized}')
                .join(', '),
            leading: _samples(color, themes),
          ),
      ]),
    );
  }

  /// The color scheme of one theme the app renders: how it is made, where
  /// the code under [projectPath] defines it, and its main roles.
  Widget _schemeCard(ColorSchemeSummary scheme) {
    final given = scheme.givenRoles;
    final path = scheme.path;
    final line = scheme.line;
    return ActionCard(
      icon: scheme.isDark
          ? Icons.dark_mode_outlined
          : Icons.light_mode_outlined,
      title: _themeLabel(scheme),
      description: given.isEmpty
          ? scheme.origin
          : QualityStrings.originTheCodeSetsRoles(
              scheme.origin,
              given.length.count(AppStrings.roleNoun),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.large,
        children: [
          if (path != null && line != null)
            FileLocationRow(
              icon: Icons.palette_outlined,
              name: QualityStrings.colorScheme,
              path: path,
              line: line,
              rootPath: projectPath,
            ),
          DetailSection(QualityStrings.roles, [
            for (final role in _shownRoles)
              if (scheme.roles[role] case final color?)
                DetailRow(color.hex, role, leading: ColorSample(color.argb)),
          ]),
        ],
      ),
    );
  }

  /// [color] in each of [themes], side by side: a color the same in every
  /// theme shows in each, so the samples line up from one color to the
  /// next.
  static Widget _samples(ColorUsage color, List<ColorSchemeSummary> themes) {
    final colors = color.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tiny,
      children: [
        for (final (index, theme) in themes.indexed)
          if (colors.length == themes.length ? colors[index] : colors.first
              case final shown)
            ColorSample(
              shown.argb,
              tooltip: '${_themeLabel(theme)}: ${shown.hex}',
            ),
      ],
    );
  }

  /// [report] in one line: the share of its judged elements that read.
  static String summaryOf(ColorContrastReport report) {
    final judged = report.checks.length;
    return judged == 0
        ? QualityStrings.noColorCouldBeJudged
        : QualityStrings.scoreOfElementsReadAtWcag(
            report.score,
            judged.count(AppStrings.elementNoun),
          );
  }

  /// The name of [scheme]'s theme, such as `Light theme`.
  static String _themeLabel(ColorSchemeSummary scheme) =>
      scheme.isDark ? QualityStrings.darkTheme : QualityStrings.lightTheme;
}
