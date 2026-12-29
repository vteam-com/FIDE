import 'package:fcheck/fcheck.dart' show ProjectMetrics;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/app_icon_review.dart';
import 'package:fide/models/color_contrast_report.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/language_catalog.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/overview_fact.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/package_lists.dart';
import 'package:fide/models/percent_of.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/models/status_tone.dart';

/// Sums up the project for the overview as one [ProjectVerdict], from the
/// analyses done so far: a measure still running is left out until it
/// ends.
class ProjectVerdictBuilder {
  ProjectVerdictBuilder._();

  /// What a source of the quality tells once it found nothing.
  static const Map<OverviewMeasureKind, String> _nothingFound = {
    OverviewMeasureKind.dartAnalyzer: QualityStrings.nothingFromDartAnalyze,
    OverviewMeasureKind.setup: QualityStrings.setupChecked,
    OverviewMeasureKind.deadParameters: QualityStrings.noDeadParameters,
    OverviewMeasureKind.packageHealth: QualityStrings.noUnsoundPackages,
  };

  /// The verdict on the project [overview] describes, of [quality], both
  /// null until the code is analyzed, with the measures of the analyses
  /// done: the issues [found] by each source of the quality measured by
  /// them alone, [coverage], [spelling], [contrast], [appIcons] and
  /// [packages].
  static ProjectVerdict of({
    ProjectOverview? overview,
    ProjectQuality? quality,
    Map<OverviewMeasureKind, List<QualityIssue>> found = const {},
    CoverageReport? coverage,
    SpellingReport? spelling,
    ColorContrastReport? contrast,
    AppIconReview? appIcons,
    PackageLists? packages,
  }) => ProjectVerdict(
    quality: quality,
    issues: overview == null || quality == null
        ? const []
        : _issues(quality, overview),
    measures: [
      if (overview != null) _code(overview.code),
      for (final MapEntry(key: kind, value: issues) in found.entries)
        OverviewMeasure(
          kind: kind,
          tone: issues.isEmpty ? StatusTone.success : StatusTone.warning,
          facts: [?_nothingFound[kind]],
        ),
      ?_accessibility(contrast),
      ?_packages(packages),
      ?_coverage(coverage),
      ?_spelling(spelling),
      if (overview != null) ...[
        ?_localization(overview),
        _architecture(overview.code),
        ?_platforms(overview),
      ],
      ?_appIcons(appIcons),
    ],
    facts: overview == null ? _factsToCome : _facts(overview),
  );

  /// The facts of [overview]'s code: its size, then its structure and
  /// comments, then its tests.
  static List<OverviewFact> _facts(ProjectOverview overview) {
    final code = overview.code;
    return [
      OverviewFact.counted(code.totalDartFiles, AppStrings.dartFileNoun),
      OverviewFact.counted(
        code.codeSizeClassArtifacts.length,
        AppStrings.classNoun,
        plural: AppStrings.classesNoun,
      ),
      OverviewFact.counted(code.totalFunctionCount, AppStrings.functionNoun),
      OverviewFact.counted(code.totalLinesOfCode, AppStrings.lineNoun),
      OverviewFact(
        (code.commentRatio * AppMetric.percent).percent,
        RunStrings.commentLines,
      ),
      OverviewFact.counted(
        code.layersCount,
        AppStrings.layerNoun,
        review: OverviewMeasureKind.architecture,
      ),
      if (code.hasTests) ...[
        OverviewFact(
          code.testCaseCount.localized,
          RunStrings.testsIn(
            code.testCaseCount,
            code.testDartFilesCount.count(AppStrings.fileNoun),
          ),
        ),
        OverviewFact(
          overview.testReachPercent.percent,
          RunStrings.reachableFromTests,
        ),
      ] else
        OverviewFact.counted(0, AppStrings.testNoun),
    ];
  }

  /// The places of [_facts], until the code is analyzed.
  static final List<OverviewFact> _factsToCome = [
    for (final label in [
      '${AppStrings.dartFileNoun}s',
      AppStrings.classesNoun,
      '${AppStrings.functionNoun}s',
      '${AppStrings.lineNoun}s',
      RunStrings.commentLines,
      '${AppStrings.layerNoun}s',
      '${AppStrings.testNoun}s',
      RunStrings.reachableFromTests,
    ])
      OverviewFact(AppStrings.pendingValue, label),
  ];

  /// The issues to look at: all the quality's, its lints included, as the
  /// Test tab's Quality view lists them, then those of the
  /// measures outside it (translations out of the ARB files), each once,
  /// then every step left between the Apple apps and Swift Package
  /// Manager only, its fix offered, as the platforms measure leaves them
  /// to tell.
  static List<QualityIssue> _issues(
    ProjectQuality quality,
    ProjectOverview overview,
  ) {
    final apple = overview.platforms.any((platform) => platform.isApple);
    final seen = <String>{};
    return [
      for (final issue in [
        ...quality.issues,
        for (final issue in overview.code.stringIssues)
          if (issue.tone.needsAttention) issue,
      ])
        if (seen.add(issue.label)) issue,
      if (apple) ...overview.cocoaPods.issues,
    ];
  }

  /// fCheck's own score, all good with no issue lowering it.
  static OverviewMeasure _code(ProjectMetrics code) => OverviewMeasure(
    kind: OverviewMeasureKind.code,
    tone: code.qualityIssues.isEmpty ? StatusTone.success : StatusTone.warning,
    score: code.complianceScore,
  );

  /// The layers of [code]'s files, all good with no import against them.
  static OverviewMeasure _architecture(ProjectMetrics code) => OverviewMeasure(
    kind: OverviewMeasureKind.architecture,
    tone: code.layersIssues.isEmpty ? StatusTone.success : StatusTone.warning,
    facts: [code.layersCount.count(AppStrings.layerNoun)],
  );

  /// The code coverage of the last full run, all good from
  /// [AppMetric.goodCoverage], its facts still telling what is left: files
  /// changed since, files no run loaded, lines never run; null while the
  /// report is read.
  static OverviewMeasure? _coverage(CoverageReport? coverage) {
    if (coverage == null) return null;
    if (coverage.measuredAt == null) {
      return const OverviewMeasure(
        kind: OverviewMeasureKind.coverage,
        tone: StatusTone.info,
        facts: [AppStrings.runAllTestsToMeasure],
      );
    }
    final percent = coverage.percent;
    final stale = coverage.stale.length;
    final notMeasured = coverage.notMeasured.length;
    final notRun = coverage.linesFound - coverage.linesHit;
    // A report holding no line reads 100%, though no run loaded the files
    final hasMeasured = coverage.linesFound > 0 || notMeasured == 0;
    final tone = StatusTone.ofScore(percent);
    return OverviewMeasure(
      kind: OverviewMeasureKind.coverage,
      tone: hasMeasured && percent >= AppMetric.goodCoverage
          ? StatusTone.success
          : tone == StatusTone.error
          ? tone
          : StatusTone.warning,
      score: percent,
      facts: [
        if (stale > 0)
          AppStrings.filesChangedSinceRunThemAgain(
            stale.count(AppStrings.fileNoun),
          )
        else if (notMeasured > 0)
          AppStrings.filesNotLoadedByAnyTest(
            notMeasured.count(AppStrings.fileNoun),
          )
        else if (notRun > 0)
          RunStrings.linesNeverRun(notRun.count(AppStrings.lineNoun))
        else
          RunStrings.linesAllRun(
            coverage.linesFound.count(AppStrings.lineNoun),
          ),
      ],
    );
  }

  /// The spelling of the app's text, what users read, all good with no
  /// unknown word in it, those only in the tests told apart; null while
  /// it is checked.
  static OverviewMeasure? _spelling(SpellingReport? spelling) {
    if (spelling == null) return null;
    final unknown = spelling.appMisspelled.length;
    final inTests = spelling.testMisspelled.length;
    return OverviewMeasure(
      kind: OverviewMeasureKind.spelling,
      tone: unknown == 0 ? StatusTone.success : StatusTone.warning,
      score: spelling.score,
      facts: [
        if (unknown > 0)
          RunStrings.wordsNotInTheWordLists(unknown.count(AppStrings.wordNoun))
        else
          RunStrings.wordsKnown(
            spelling.appDistinctWords.count(AppStrings.wordNoun),
          ),
        if (inTests > 0) RunStrings.localizedMoreInTests(inTests.localized),
      ],
    );
  }

  /// The texts and colors judged at WCAG 2 level AA, all good when none
  /// could be; null while judged.
  static OverviewMeasure? _accessibility(ColorContrastReport? contrast) {
    if (contrast == null) return null;
    if (contrast.checks.isEmpty) {
      return const OverviewMeasure(
        kind: OverviewMeasureKind.accessibility,
        tone: StatusTone.success,
        facts: [QualityStrings.noColorCouldBeJudged],
      );
    }
    final judged = contrast.checks.length.count(AppStrings.elementNoun);
    final failing = contrast.findings.length;
    return OverviewMeasure(
      kind: OverviewMeasureKind.accessibility,
      tone: failing == 0 ? StatusTone.success : StatusTone.warning,
      score: contrast.score,
      facts: [
        failing == 0
            ? RunStrings.judgedAtWcagAa(judged)
            : RunStrings.localizedOfJudgedBelowWcagAa(
                failing.localized,
                judged,
              ),
      ],
    );
  }

  /// The project's translations, all good with none missing; null for a
  /// project without ARB files.
  static OverviewMeasure? _localization(ProjectOverview overview) {
    final languages = overview.languages;
    if (languages.isEmpty) return null;
    final missing = overview.missingTranslations;
    final expected = overview.translations.length * (languages.length - 1);
    final translated = percentOf(
      (expected - missing).clamp(0, expected),
      expected,
    );
    return OverviewMeasure(
      kind: OverviewMeasureKind.localization,
      tone: missing == 0 ? StatusTone.success : StatusTone.warning,
      score: translated,
      facts: [
        languages.map(LanguageCatalog.badgeOf).join(' '),
        if (missing > 0)
          missing.count(AppStrings.missingTranslationNoun)
        else
          overview.translations.length.count(AppStrings.stringNoun),
      ],
    );
  }

  /// The packages pub.dev has newer versions of, all good with none to
  /// review, counted as the Packages tab lists them; null while checked or
  /// when the check failed. A newer version pub can't resolve with the
  /// others is no alarm, and the packages at risk, weak or dead are
  /// quality issues.
  static OverviewMeasure? _packages(PackageLists? packages) {
    if (packages == null) return null;
    return OverviewMeasure(
      kind: OverviewMeasureKind.packages,
      tone: packages.reviewTone,
      facts: [packages.reviewFact],
    );
  }

  /// The platforms the project has an app for, by name, all good once its Apple
  /// apps are off CocoaPods, which goes unsaid; null while they aren't, as
  /// the CocoaPods issues tell it with their fixes.
  static OverviewMeasure? _platforms(ProjectOverview overview) {
    final platforms = overview.platforms;
    final apple = platforms.any((platform) => platform.isApple);
    if (apple && !overview.cocoaPods.isDone) return null;
    return OverviewMeasure(
      kind: OverviewMeasureKind.platforms,
      tone: StatusTone.success,
      facts: [
        AppStrings.positionOf(
          platforms.length.localized,
          FlutterPlatform.values.length.localized,
        ),
        FlutterPlatform.values
            .where(platforms.contains)
            .map((platform) => platform.displayName)
            .join(', '),
      ],
    );
  }

  /// The app icons of every platform, all good with no problem; null
  /// while reviewed.
  static OverviewMeasure? _appIcons(AppIconReview? review) {
    if (review == null) return null;
    final problems = review.issues.length;
    return OverviewMeasure(
      kind: OverviewMeasureKind.appIcons,
      tone: problems == 0 ? StatusTone.success : StatusTone.warning,
      facts: [
        if (problems == 0)
          AppStrings.allGood
        else
          AppStrings.problemsOnPlatforms(
            problems.count(AppStrings.problemNoun),
            review.brokenPlatformLabels.join(', '),
          ),
      ],
    );
  }
}
