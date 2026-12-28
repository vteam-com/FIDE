import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/test_suite.dart';
import 'package:fide/panels/left/test_panel.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/services/affected_test_runner.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/widget_services/coverage_view.dart';
import 'package:fide/widget_services/project_quality_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test_support.dart';

void main() {
  const root = '/project';
  const cart = '$root/lib/cart.dart';
  const unitTest = 'test/cart_test.dart';
  const widgetTest = 'test/cart_screen_test.dart';
  const suite = TestSuite(unitTests: [unitTest], widgetTests: [widgetTest]);
  const score = 90;
  const gapLine = 4;
  const structureLine = '2 test files';

  final report = CoverageReport(
    rootPath: root,
    measuredAt: DateTime(2026),
    files: [
      FileCoverage(
        path: cart,
        state: CoverageState.measured,
        lineHits: const {gapLine: 0},
        gaps: [
          CoverageGap(
            location: const SourceLocation(cart, gapLine),
            name: 'Cart.total',
            lines: const [gapLine],
            kind: CoverageGapKind.untested,
          ),
        ],
      ),
    ],
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Pumps the Test tab, the project's quality being [quality], its tests
  /// run by [tests]; returns its provider container.
  Future<ProviderContainer> pump(
    WidgetTester tester,
    _FakeTestRunner tests, {
    ProjectQuality? quality,
  }) async {
    final container = await pumpApp(
      tester,
      const TestPanel(projectPath: root),
      overrides: [
        projectQualityProvider.overrideWithValue(quality),
        coverageProvider.overrideWith((_) async => report),
        testRunnerProvider.overrideWithValue(tests),
        affectedTestRunnerProvider.overrideWithValue(_FakeAffectedTests()),
      ],
    );
    await tester.pumpAndSettle();
    return container;
  }

  /// Runs the action whose button is labeled [label].
  Future<void> run(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).hitTestable().first);
    await tester.pumpAndSettle();
  }

  /// Lets the run's status reset and its message bar go, once checked.
  Future<void> finish(WidgetTester tester) async {
    await tester.pump(AppDuration.messageError);
    await tester.pumpAndSettle();
  }

  testWidgets('opens on Quality, saying the project is being analyzed', (
    tester,
  ) async {
    await pump(tester, _FakeTestRunner());

    expect(find.text('Quality'), findsOneWidget);
    expect(find.text('Tests'), findsOneWidget);
    expect(find.text('Coverage'), findsOneWidget);
    expect(find.text('Analyzing the project’s quality…'), findsOneWidget);
  });

  testWidgets('shows the project\'s quality, its tab counting its issues', (
    tester,
  ) async {
    await pump(
      tester,
      _FakeTestRunner(),
      quality: const ProjectQuality(
        score: score,
        issues: [QualityIssue(label: 'Members out of order', aiVerb: null)],
      ),
    );

    expect(find.byType(ProjectQualityCard), findsOneWidget);
    expect(find.text('Members out of order'), findsWidgets);
  });

  testWidgets('Coverage shows the last full run\'s coverage', (tester) async {
    await pump(tester, _FakeTestRunner());

    await tester.tap(find.text('Coverage'));
    await tester.pumpAndSettle();

    expect(find.byType(CoverageView), findsOneWidget);
    expect(find.text('Code no test runs'), findsOneWidget);
  });

  testWidgets('Tests lists the runs, Run All Tests running every test with '
      'coverage and telling how it went', (tester) async {
    final tests = _FakeTestRunner();
    await pump(tester, tests);
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();

    expect(find.text('Run All Tests'), findsOneWidget);
    expect(find.text('Unit Tests'), findsOneWidget);
    expect(find.text('Widget Tests'), findsOneWidget);
    expect(find.text('Validate Tests'), findsOneWidget);

    await run(tester, TestStrings.runAllTests);
    expect(tests.runs, 1);
    expect(tests.selection, isNull);
    expect(find.text(TestStrings.testsCompletedSuccessfully), findsWidgets);

    await finish(tester);
  });

  testWidgets('Unit Tests and Widget Tests run their kind of tests alone', (
    tester,
  ) async {
    final tests = _FakeTestRunner();
    await pump(tester, tests);
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();

    await run(tester, TestStrings.unitTests);
    expect(tests.selection?.call(suite), [unitTest]);

    await run(tester, TestStrings.widgetTests);
    expect(tests.selection?.call(suite), [widgetTest]);

    await finish(tester);
  });

  testWidgets('Run Affected Tests runs what the changes reach, saying none '
      'failed', (tester) async {
    final tests = _FakeTestRunner();
    await pump(tester, tests);
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();

    await run(tester, 'Run Affected Tests');

    expect(tests.runs, 0);
    expect(find.textContaining(affectedLine), findsOneWidget);
    expect(find.text('No affected test failed'), findsWidgets);

    await finish(tester);
  });

  testWidgets('a failed run says some tests failed', (tester) async {
    final tests = _FakeTestRunner(exitCode: 1);
    await pump(tester, tests);
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();

    await run(tester, TestStrings.unitTests);

    expect(find.text('Some tests failed'), findsOneWidget);

    await finish(tester);
  });

  testWidgets('Validate Tests reports how the tests are organized', (
    tester,
  ) async {
    final tests = _FakeTestRunner();
    await pump(tester, tests);
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();

    await run(tester, TestStrings.validateTests);

    expect(find.textContaining(structureLine), findsOneWidget);
    expect(tests.runs, 0);

    await finish(tester);
  });

  testWidgets('Validate Tests says to create test/ when there is none', (
    tester,
  ) async {
    final tests = _FakeTestRunner(exitCode: TestRunner.noTestsExitCode);
    await pump(tester, tests);
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();

    await run(tester, TestStrings.validateTests);

    expect(find.textContaining(TestStrings.noTestDirectory), findsOneWidget);

    await finish(tester);
  });
}

/// What [_FakeAffectedTests] prints.
const String affectedLine = 'the affected tests';

/// An [AffectedTestRunner] running nothing and printing [affectedLine].
class _FakeAffectedTests implements AffectedTestRunner {
  @override
  Future<int> run(String projectPath, BuildOutput output) async {
    output.onOutput(affectedLine);
    return 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A [TestRunner] running nothing: each run ends with [exitCode], the
/// selection it was given kept, and the structure reported is one line.
class _FakeTestRunner implements TestRunner {
  /// Creates a runner whose runs end with [exitCode].
  _FakeTestRunner({this.exitCode = 0});

  /// The exit code of every run and report.
  final int exitCode;

  /// How many test runs started.
  int runs = 0;

  /// The tests the last run picked; null for every test, with coverage.
  TestSelection? selection;

  @override
  Future<int> run(
    String projectPath,
    BuildOutput output, {
    TestSelection? select,
  }) async {
    runs++;
    selection = select;
    return exitCode;
  }

  @override
  Future<int> reportStructure(String projectPath, BuildOutput output) async {
    if (exitCode == 0) output.onOutput('2 test files');
    return exitCode;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
