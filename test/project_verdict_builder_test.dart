import 'dart:convert';

import 'package:fcheck/fcheck.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/app_icon_review.dart';
import 'package:fide/models/cocoa_pods_migration.dart';
import 'package:fide/models/color_contrast_report.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/localization_data.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/package_lists.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/wcag_color.dart';
import 'package:fide/services/project_verdict_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

/// The project the reports below describe.
const String _root = '/demo';

/// The file the coverage and contrast reports read.
const String _file = '$_root/lib/main.dart';

/// A quality score needing no attention.
const ProjectQuality _clean = ProjectQuality(
  score: AppMetric.maxScore,
  issues: [],
);

/// A run line, as `lcov.info` counts it.
const int _ran = 1;

/// A line never run.
const int _neverRan = 0;

/// The first and second lines of [_file].
const int _line1 = 1;
const int _line2 = 2;

/// The distinct words the spelling reports checked in the app.
const int _appWords = 10;

/// A text color failing on white, and white.
const WcagColor _grey = WcagColor(0xFF9E9E9E);
const WcagColor _white = WcagColor(0xFFFFFFFF);

/// fCheck's metrics of a project with no tests, of one with a test, and
/// of one whose Spanish ARB file misses two of the English strings.
late ProjectMetrics _untested;
late ProjectMetrics _tested;
late ProjectMetrics _localized;

/// fCheck's metrics of a project made of [files], by relative path.
ProjectMetrics _metricsOf(Map<String, String> files) {
  final project = tempDir('verdict_');
  files.forEach(
    (path, content) => writeFile(p.join(project.path, path), content),
  );
  final metrics = AnalyzeFolder(project).analyze();
  return metrics;
}

/// The overview of a project of [code] on [platforms].
ProjectOverview _overview({
  ProjectMetrics? code,
  Set<FlutterPlatform> platforms = const {FlutterPlatform.android},
  CocoaPodsMigration cocoaPods = CocoaPodsMigration.none,
  List<String> languages = const [],
  List<ArbComparison> translations = const [],
}) => ProjectOverview(
  code: code ?? _untested,
  languages: languages,
  platforms: platforms,
  cocoaPods: cocoaPods,
  translations: translations,
  analyzedFrom: DateTime.utc(2026),
);

/// The verdict on [overview] (a clean Android project by default) of
/// [quality], with the reports given.
ProjectVerdict _verdict({
  ProjectOverview? overview,
  ProjectQuality quality = _clean,
  CoverageReport? coverage,
  SpellingReport? spelling,
  ColorContrastReport? contrast,
  AppIconReview? appIcons,
  PackageLists? packages,
}) => ProjectVerdictBuilder.of(
  overview: overview ?? _overview(),
  quality: quality,
  coverage: coverage,
  spelling: spelling,
  contrast: contrast,
  appIcons: appIcons,
  packages: packages,
);

/// The measure of [kind] in [verdict]; null when it is left out.
OverviewMeasure? _measure(ProjectVerdict verdict, OverviewMeasureKind kind) =>
    verdict.measures.where((measure) => measure.kind == kind).firstOrNull;

/// A coverage report of [files], measured now.
CoverageReport _coverage(List<FileCoverage> files) =>
    CoverageReport(rootPath: _root, measuredAt: DateTime.now(), files: files);

/// [_file] measured with [lineHits].
FileCoverage _measured(Map<int, int> lineHits) => FileCoverage(
  path: _file,
  state: CoverageState.measured,
  lineHits: lineHits,
);

/// A spelling report of [_appWords] app words, unknown [words] found at
/// [path].
SpellingReport _spelling(List<(String word, String path)> words) =>
    SpellingReport(
      rootPath: _root,
      wordsChecked: _appWords,
      distinctWords: _appWords,
      appDistinctWords: _appWords,
      findings: [
        for (final (word, path) in words)
          SpellingFinding(location: SourceLocation(path, _line1), word: word),
      ],
    );

/// A text drawn in [foreground] on white, failing when [failure] says.
ColorContrastCheck _check(WcagColor foreground, {ColorContrastKind? failure}) =>
    ColorContrastCheck(
      element: ColorContrastElement.text,
      path: _file,
      line: _line1,
      foreground: 'text',
      foregroundColor: foreground,
      background: 'Colors.white',
      backgroundColor: _white,
      failure: failure,
    );

/// A package pub.dev has a newer version of, under a security advisory
/// when [advisory].
PubOutdatedPackage _outdated(String name, {bool advisory = false}) =>
    PubOutdatedPackage(
      name: name,
      kind: PubOutdatedPackage.directKind,
      current: '1.0.0',
      resolvable: '2.0.0',
      latest: '2.0.0',
      isCurrentAffectedByAdvisory: advisory,
    );

/// The packages lists with [toReview] alone.
PackageLists _packages(List<PubOutdatedPackage> toReview) => PackageLists(
  dead: const [],
  toReview: toReview,
  heldBack: const [],
  upToDate: const [],
);

void main() {
  setUpAll(() {
    const pubspec = 'name: demo\n';
    const app = 'int twice(int value) => value * 2;\n';
    _untested = _metricsOf({'pubspec.yaml': pubspec, 'lib/main.dart': app});
    _tested = _metricsOf({
      'pubspec.yaml': pubspec,
      'lib/main.dart': app,
      'test/main_test.dart':
          "import 'package:demo/main.dart';\n\n"
          'void main() {\n  test(\'twice\', () => twice(1));\n}\n',
    });
    _localized = _metricsOf({
      'pubspec.yaml':
          'name: demo\ndependencies:\n  flutter:\n    sdk: flutter\n'
          'flutter:\n  generate: true\n',
      'lib/main.dart': app,
      'lib/l10n/app_en.arb': jsonEncode({
        '@@locale': 'en',
        'hello': 'Hello',
        'stop': 'Stop',
      }),
      'lib/l10n/app_es.arb': jsonEncode({'@@locale': 'es'}),
    });
  });

  test('a project tells fCheck\'s score, its architecture and '
      'platforms, the analyses still running left out', () {
    final verdict = _verdict();

    expect(verdict.measures.map((measure) => measure.kind), [
      OverviewMeasureKind.code,
      OverviewMeasureKind.architecture,
      OverviewMeasureKind.platforms,
    ]);
    // The demo's one function is reached by nothing, as fCheck tells
    expect(verdict.measures.map((measure) => measure.isGood), [
      false,
      true,
      true,
    ]);
    expect(
      _measure(verdict, OverviewMeasureKind.code)!.score,
      _untested.complianceScore,
    );
    expect(_measure(verdict, OverviewMeasureKind.platforms)!.facts, [
      '1 of ${FlutterPlatform.values.length}',
      FlutterPlatform.android.displayName,
    ]);
    expect(verdict.issues, isEmpty);
  });

  test('tells the code at a glance, how far tests reach once there are '
      'some', () {
    final untested = [for (final fact in _verdict().facts) fact.text];
    expect(untested, contains('1 Dart file'));
    expect(untested.last, '0 tests');

    final tested = [
      for (final fact in _verdict(overview: _overview(code: _tested)).facts)
        fact.text,
    ];
    expect(tested, contains('1 test in 1 file'));
    expect(tested.last, endsWith('% reachable from tests'));
    expect(tested, isNot(contains('0 tests')));
  });

  test('holds the place of each fact until the code is analyzed', () {
    final toCome = ProjectVerdictBuilder.of().facts;
    final known = _verdict(overview: _overview(code: _tested)).facts;
    expect(toCome.length, known.length);
    expect(
      toCome.map((fact) => fact.value),
      everyElement(AppStrings.pendingValue),
    );
  });

  test('a source of the quality is all good once it found nothing', () {
    final verdict = ProjectVerdictBuilder.of(
      found: const {
        OverviewMeasureKind.setup: [],
        OverviewMeasureKind.deadParameters: [QualityIssue(label: 'Dead')],
      },
    );
    expect(_measure(verdict, OverviewMeasureKind.setup)!.isGood, isTrue);
    expect(
      _measure(verdict, OverviewMeasureKind.deadParameters)!.isGood,
      isFalse,
    );
    // Its issue tells it
    expect(verdict.toLook, isEmpty);
  });

  test('tells the layers at a glance, opening the architecture graph', () {
    final layers = _verdict().facts.singleWhere(
      (fact) => fact.label.startsWith('layer'),
    );
    expect(layers.review, OverviewMeasureKind.architecture);
  });

  test('lists the issues once each, information included, then what is left of '
      'CocoaPods on an Apple app, whose platforms it leaves unsaid', () {
    const warning = QualityIssue(label: 'Magic numbers');
    const info = QualityIssue(label: 'Hints', tone: StatusTone.info);
    const again = QualityIssue(label: 'Magic numbers', tone: StatusTone.error);
    const quality = ProjectQuality(
      score: AppMetric.maxScore,
      issues: [warning, info, again],
    );
    const pods = CocoaPodsMigration(
      projectPath: _root,
      podPlatforms: {FlutterPlatform.ios},
    );

    final apple = _verdict(
      quality: quality,
      overview: _overview(platforms: {FlutterPlatform.ios}, cocoaPods: pods),
    );
    expect(apple.issues, [warning, info, ...pods.issues]);
    expect(pods.issues, isNotEmpty);
    expect(_measure(apple, OverviewMeasureKind.platforms), isNull);

    final android = _verdict(
      quality: quality,
      overview: _overview(cocoaPods: pods),
    );
    expect(android.issues, [warning, info]);
  });

  group('code coverage', () {
    OverviewMeasure? coverageOf(CoverageReport report) =>
        _measure(_verdict(coverage: report), OverviewMeasureKind.coverage);

    test('asks for a run until one measured it', () {
      final measure = coverageOf(
        CoverageReport(rootPath: _root, measuredAt: null),
      )!;
      expect(measure.tone, StatusTone.info);
      expect(measure.facts, ['Run All Tests in the Test panel to measure it']);
      expect(_measure(_verdict(), OverviewMeasureKind.coverage), isNull);
    });

    test('is all good once every line ran', () {
      final measure = coverageOf(
        _coverage([
          _measured({_line1: _ran, _line2: _ran}),
        ]),
      )!;
      expect(measure.tone, StatusTone.success);
      expect(measure.score, AppMetric.maxScore);
      expect(measure.facts, ['2 lines all run']);
    });

    test('is all good from the good coverage, telling what is left', () {
      OverviewMeasure ranOf(int ran) => coverageOf(
        _coverage([
          _measured({
            for (var line = _line1; line <= AppMetric.percent; line++)
              line: line <= ran ? _ran : _neverRan,
          }),
        ]),
      )!;
      final good = ranOf(AppMetric.goodCoverage);
      expect(good.tone, StatusTone.success);
      expect(good.score, AppMetric.goodCoverage);
      expect(good.facts, ['10 lines never run']);

      final below = ranOf(AppMetric.goodCoverage - 1);
      expect(below.tone, StatusTone.warning);
      expect(below.facts, ['11 lines never run']);
    });

    test('is worth a look when the run measured no line', () {
      final measure = coverageOf(
        _coverage([
          FileCoverage(path: _file, state: CoverageState.notMeasured),
        ]),
      )!;
      expect(measure.tone, StatusTone.warning);
      expect(measure.facts, ['1 file not loaded by any test run']);
    });

    test('counts the lines never run, a warning unless the score is an '
        'error', () {
      final half = coverageOf(
        _coverage([
          _measured({_line1: _ran, _line2: _neverRan}),
        ]),
      )!;
      expect(half.tone, StatusTone.warning);
      expect(half.facts, ['1 line never run']);

      final none = coverageOf(
        _coverage([
          _measured({_line1: _neverRan, _line2: _neverRan}),
        ]),
      )!;
      expect(none.tone, StatusTone.error);
      expect(none.score, 0);
      expect(none.facts, ['2 lines never run']);
    });

    test('tells the files changed since first, then those no run '
        'loaded', () {
      final stale = coverageOf(
        _coverage([
          _measured({_line1: _ran}),
          FileCoverage(path: '$_root/lib/a.dart', state: CoverageState.stale),
          FileCoverage(
            path: '$_root/lib/b.dart',
            state: CoverageState.notMeasured,
          ),
        ]),
      )!;
      expect(stale.tone, StatusTone.success);
      expect(stale.facts, ['1 file changed since: run them again']);

      final unloaded = coverageOf(
        _coverage([
          _measured({_line1: _ran}),
          FileCoverage(
            path: '$_root/lib/b.dart',
            state: CoverageState.notMeasured,
          ),
        ]),
      )!;
      expect(unloaded.tone, StatusTone.success);
      expect(unloaded.facts, ['1 file not loaded by any test run']);
    });
  });

  test('spelling counts the app\'s unknown words, those only in tests '
      'apart', () {
    final clean = _measure(
      _verdict(spelling: _spelling([])),
      OverviewMeasureKind.spelling,
    )!;
    expect(clean.tone, StatusTone.success);
    expect(clean.facts, ['$_appWords words known']);

    final misspelled = _measure(
      _verdict(
        spelling: _spelling([
          ('teh', _file),
          ('fixure', '$_root/test/a_test.dart'),
        ]),
      ),
      OverviewMeasureKind.spelling,
    )!;
    expect(misspelled.tone, StatusTone.warning);
    expect(misspelled.facts, [
      '1 word not in the word lists',
      '1 more in tests',
    ]);
  });

  test('accessibility tells the elements below WCAG AA, all good when '
      'nothing was judged', () {
    OverviewMeasure? of(List<ColorContrastCheck> checks) => _measure(
      _verdict(contrast: ColorContrastReport(checks: checks, fileCount: 1)),
      OverviewMeasureKind.accessibility,
    );

    expect(of(const [])!.isGood, isTrue);
    expect(of(const [])!.score, isNull);
    final passing = of([_check(const WcagColor(0xFF000000))])!;
    expect(passing.tone, StatusTone.success);
    expect(passing.facts, ['1 element at WCAG AA']);
    final failing = of([
      _check(const WcagColor(0xFF000000)),
      _check(_grey, failure: ColorContrastKind.lowContrast),
    ])!;
    expect(failing.tone, StatusTone.warning);
    expect(failing.facts, ['1 of 2 elements below WCAG AA']);
  });

  test('localization scores the translations made, left out without ARB '
      'files', () {
    expect(_measure(_verdict(), OverviewMeasureKind.localization), isNull);
    final translations = [
      ArbComparison(key: 'hello', englishValue: 'Hello', otherValues: {}),
      ArbComparison(key: 'stop', englishValue: 'Stop', otherValues: {}),
    ];

    final missing = _measure(
      _verdict(
        overview: _overview(
          code: _localized,
          languages: ['en', 'es'],
          translations: translations,
        ),
      ),
      OverviewMeasureKind.localization,
    )!;
    expect(missing.tone, StatusTone.warning);
    expect(missing.score, 0);
    expect(missing.facts, ['EN ES', '2 missing translations']);

    final alone = _measure(
      _verdict(
        overview: _overview(languages: ['en'], translations: translations),
      ),
      OverviewMeasureKind.localization,
    )!;
    expect(alone.tone, StatusTone.success);
    expect(alone.score, AppMetric.maxScore);
    expect(alone.facts, ['EN', '2 strings']);
  });

  test('packages count those to review, an advisory making it urgent', () {
    OverviewMeasure? of(List<PubOutdatedPackage> toReview) => _measure(
      _verdict(packages: _packages(toReview)),
      OverviewMeasureKind.packages,
    );

    final upToDate = of(const [])!;
    expect(upToDate.tone, StatusTone.success);
    expect(upToDate.facts, ['All up to date']);
    final newer = of([_outdated('http')])!;
    expect(newer.tone, StatusTone.warning);
    expect(newer.facts, ['1 package to review']);
    expect(of([_outdated('http', advisory: true)])!.tone, StatusTone.error);
  });

  test('app icons tell their problems and the platforms having them', () {
    final good = _measure(
      _verdict(
        appIcons: const AppIconReview(platforms: [], issues: []),
      ),
      OverviewMeasureKind.appIcons,
    )!;
    expect(good.tone, StatusTone.success);
    expect(good.facts, ['All good']);

    const problem = AppIconProblem(
      platformId: 'ios',
      platformLabel: 'iOS',
      filePath: '$_root/ios/icon.png',
      message: 'Missing',
    );
    final broken = _measure(
      _verdict(
        appIcons: const AppIconReview(
          platforms: [],
          issues: [problem, problem],
        ),
      ),
      OverviewMeasureKind.appIcons,
    )!;
    expect(broken.tone, StatusTone.warning);
    expect(broken.facts, ['2 problems on iOS']);
  });
}
