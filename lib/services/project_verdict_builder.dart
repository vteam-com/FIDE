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

  /// The verdict on the project [overview] describes, of [quality], with
  /// the measures of the analyses done: [coverage], [spelling],
  /// [contrast], [appIcons] and [packages].
  static ProjectVerdict of({
    required ProjectOverview overview,
    required ProjectQuality quality,
    CoverageReport? coverage,
    SpellingReport? spelling,
    ColorContrastReport? contrast,
    AppIconReview? appIcons,
    PackageLists? packages,
  }) {
    final code = overview.code;
    return ProjectVerdict(
      quality: quality,
      issues: _issues(quality, overview),
      measures: [
        _quality(quality),
        ?_coverage(coverage),
        ?_spelling(spelling),
        ?_accessibility(contrast),
        ?_localization(overview),
        ?_packages(packages),
        ?_platforms(overview),
        OverviewMeasure(
          kind: OverviewMeasureKind.architecture,
          tone: code.layersIssues.isEmpty
              ? StatusTone.success
              : StatusTone.warning,
          facts: [code.layersCount.count(AppStrings.layerNoun)],
        ),
        ?_appIcons(appIcons),
      ],
      facts: [
        OverviewFact.counted(code.totalLinesOfCode, AppStrings.lineNoun),
        OverviewFact.counted(code.totalDartFiles, AppStrings.dartFileNoun),
        OverviewFact.counted(
          code.codeSizeClassArtifacts.length,
          AppStrings.classNoun,
          plural: AppStrings.classesNoun,
        ),
        OverviewFact.counted(code.totalFunctionCount, AppStrings.functionNoun),
        OverviewFact.counted(
          code.layersCount,
          AppStrings.layerNoun,
          review: OverviewMeasureKind.architecture,
        ),
        OverviewFact(
          '${(code.commentRatio * AppMetric.percent).round()}%',
          RunStrings.commentLines,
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
            '${overview.testReachPercent}%',
            RunStrings.reachableFromTests,
          ),
        ] else
          OverviewFact.counted(0, AppStrings.testNoun),
      ],
    );
  }

  /// The issues asking the user to act: the quality's, then those of the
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
      for (final issue in [...quality.issues, ...overview.code.stringIssues])
        if (issue.tone.needsAttention && seen.add(issue.label)) issue,
      if (apple) ...overview.cocoaPods.issues,
    ];
  }

  /// The quality score, all good while nothing needs attention.
  static OverviewMeasure _quality(ProjectQuality quality) => OverviewMeasure(
    kind: OverviewMeasureKind.quality,
    tone: quality.needsAttention ? StatusTone.warning : StatusTone.success,
    score: quality.score,
  );

  /// The code coverage of the last full run, all good once complete:
  /// every line run, none changed since, no file left unloaded; null
  /// while the report is read.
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
    final isComplete = notRun == 0 && stale == 0 && notMeasured == 0;
    final tone = StatusTone.ofScore(percent);
    return OverviewMeasure(
      kind: OverviewMeasureKind.coverage,
      tone: isComplete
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

  /// The texts and colors judged at WCAG 2 level AA; null while judged or
  /// when nothing could be.
  static OverviewMeasure? _accessibility(ColorContrastReport? contrast) {
    if (contrast == null || contrast.checks.isEmpty) return null;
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
    final review = packages.toReview;
    final urgent = packages.isUrgent;
    return OverviewMeasure(
      kind: OverviewMeasureKind.packages,
      tone: review.isEmpty
          ? StatusTone.success
          : urgent
          ? StatusTone.error
          : StatusTone.warning,
      facts: [
        if (review.isEmpty)
          AppStrings.allUpToDate
        else
          AppStrings.packagesToReview(
            review.length.count(AppStrings.packageNoun),
          ),
      ],
    );
  }

  /// The platforms the project has an app for, all good once its Apple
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
        RunStrings.platformsCountOfValuesCount(
          platforms.length.localized,
          FlutterPlatform.values.length.localized,
        ),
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
