// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the Test tab: test runs and code coverage.
class TestStrings {
  TestStrings._();

  /// The help [TestStrings.runAllTests] shows.
  static const List<String> runAllTestsDetails = [
    'Runs every test under test/, unit tests and widget tests, measuring line and branch coverage',
    'Writes coverage/lcov.info, which the Coverage views read',
    'Counts the files of lib no test imports, at 0%',
    'Reports test failures; coverage is measured even when some fail',
    'Integration tests (integration_test/) need a device and are not included',
  ];

  /// The help [TestStrings.runAffectedTests] shows.
  static const List<String> runAffectedTestsDetails = [
    'Runs the test files under test/ reaching a file changed since the last commit, through imports, exports and parts',
    'Runs every test when a change can\'t be followed so, such as pubspec.yaml, an asset or a translation',
    'Tests reading a file by its path are not followed: Run All Tests runs them',
    'Coverage is not measured',
  ];

  /// The help [TestStrings.unitTests] shows.
  static const List<String> unitTestsDetails = [
    'Runs the test files under test/ that have no widget tests (no testWidgets)',
    'Fast execution for pure Dart business logic',
    'No Flutter rendering or UI dependencies',
    'Good for TDD and continuous integration',
    'Typically the largest set of tests',
  ];

  /// The help [TestStrings.widgetTests] shows.
  static const List<String> widgetTestsDetails = [
    'Runs the test files under test/ that call testWidgets',
    'Tests individual widgets and their behavior',
    'Verifies UI interactions and rendering',
    'Useful for component testing',
    'Require test environment setup',
  ];

  /// The help [TestStrings.validateTests] shows.
  static const List<String> validateTestsDetails = [
    'Validates test organization and naming conventions',
    'Checks test file locations',
    'Validates test naming patterns',
    'Sorts tests into unit and widget tests',
    'Helps maintain test quality standards',
  ];

  /// The `Ignore in Coverage` text.
  static const String ignoreInCoverage = 'Ignore in Coverage';

  /// The `Coverage` text: the Test tab's view of the code tests run.
  static const String coverage = 'Coverage';

  /// Where the errors Fix Errors sends come from, in the Test tab.
  static const String aiErrorsOfTests = 'a test run';

  /// The `Tests completed successfully` text.
  static const String testsCompletedSuccessfully =
      'Tests completed successfully';

  /// The Test tab's action running every test, measuring coverage.
  static const String runAllTests = 'Run All Tests';

  /// What [runAllTests] does.
  static const String runAllTestsDescription =
      'Run every test and measure coverage';

  /// The Test tab's action running the tests the changes can break.
  static const String runAffectedTests = 'Run Affected Tests';

  /// What [runAffectedTests] does.
  static const String runAffectedTestsDescription =
      'Run only the tests the uncommitted changes can break';

  /// [runAffectedTests]' outcome once it succeeded, also when no test
  /// needed to run.
  static const String noAffectedTestFailed = 'No affected test failed';

  /// Tells [runAffectedTests] has nothing to follow.
  static const String noUncommittedChanges =
      'No file changed since the last commit: no test to run';

  /// Tells every test runs, as imports don't tell what [file] changes.
  static String runningEveryTestFor(String file) =>
      'Running every test: imports don\'t tell which ones $file affects';

  /// Tells no test reaches the changed files, [changed] such as
  /// `2 files`.
  static String noTestReaches(String changed) =>
      'No test reaches the $changed changed';

  /// Tells [tests], such as `3 test files`, reach the changed files,
  /// [changed] such as `2 files`.
  static String testFilesReach(String tests, String changed) =>
      'Running $tests reaching the $changed changed:';

  /// One `test file`, as counted.
  static const String testFileNoun = 'test file';

  /// The Test tab's action running the unit tests alone.
  static const String unitTests = 'Unit Tests';

  /// What [unitTests] does.
  static const String unitTestsDescription = 'Run only unit tests';

  /// The Test tab's action running the widget tests alone.
  static const String widgetTests = 'Widget Tests';

  /// What [widgetTests] does.
  static const String widgetTestsDescription = 'Run Flutter widget tests';

  /// The Test tab's action checking how the tests are organized.
  static const String validateTests = 'Validate Tests';

  /// What [validateTests] does.
  static const String validateTestsDescription =
      'Check test file structure and naming';

  /// [validateTests]' outcome once it succeeded.
  static const String testStructureValidated = 'Test structure validated';

  /// [validateTests]' outcome when the project has no tests.
  static const String noTestDirectory =
      'No test directory found: create test/ to add tests';

  /// The prefix of a failure of [validateTests].
  static const String testStructureError = 'Test structure error: ';

  /// The `Left {entryPoints} out of the coverage report` text, given its values.
  static String leftEntryPointsOutOfTheCoverage(String entryPoints) =>
      'Left $entryPoints out of the coverage report';

  /// The `Writing the tests of {shown}…` text, given its values.
  static String writingTheTestsOfShown(String shown) =>
      'Writing the tests of $shown…';

  /// The `{widget} (no sample of {type})` text, given its values.
  static String widgetNoSampleOfType(String widget, String type) =>
      '$widget (no sample of $type)';

  /// The `Coverage stale` text.
  static const String coverageStale = 'Coverage stale';

  /// The `Coverage not measured` text.
  static const String coverageNotMeasured = 'Coverage not measured';

  /// The `Coverage {percent}` text, given its values.
  static String coveragePercent(String percent) => 'Coverage $percent';

  /// The files of the project no test run loaded, so none of their lines
  /// ran.
  static const String filesNoTestLoads = 'Files no test loads';

  /// What was found of a file no test run loaded.
  static const String neverLoaded = 'never loaded';

  /// The declaration [name] and its lines no test runs, [ranges] such as
  /// `12-15, 20`.
  static String gapLines(String name, String ranges) => '$name, lines $ranges';

  /// Tells a test was written running [ran] of the [asked] lines no test
  /// ran.
  static String testRunsLines(int ran, int asked) =>
      'Wrote a test that passes and runs $ran of the $asked lines never '
      'run: Refresh to measure it.';

  /// Tells why no test can run the lines [ranges] on this computer.
  static String linesRunElsewhere(String ranges) =>
      'No test can run lines $ranges on this computer: they are for other '
      'systems. Run the tests on one of them to measure these lines.';

  /// Tells the AI found no fit test, for [reason].
  static String noFitTest(String reason) =>
      'No reliable test can run these lines: $reason';

  /// Tells no test was kept, the last attempt failing with [problem].
  static String noTestKept(String problem) =>
      'No test kept: none compiled, passed and ran the lines. The last '
      'attempt: $problem';

  /// The step writing the test of [name], at the attempt [tried].
  static String writingTestAttempt(String name, int tried) => tried == 1
      ? 'Writing a test of $name…'
      : 'Writing a test of $name, attempt $tried…';

  /// The `Checking the test…` text.
  static const String checkingTheTest = 'Checking the test…';

  /// The `Checking what the test notices…` text.
  static const String checkingTheChecks = 'Checking what the test notices…';

  /// Added when the test still passes once [before], at [line], is
  /// [after].
  static String testMisses(int line, String before, String after) =>
      'It still passes with `$after` instead of `$before` at line $line, so '
      'review its checks.';

  /// The `Running the test…` text.
  static const String runningTheTest = 'Running the test…';

  /// The change named in a compile check of a test.
  static const String writingTheTest = 'Writing the test';

  /// The name of the group holding the tests written for [name].
  static String coverageGroup(String name) => '$name coverage';

  /// Asks to measure the coverage before a test can be written for it.
  static const String measureCoverageFirst =
      'Run All Tests first (the Test tab\'s Coverage view): I need to know '
      'which lines no test runs.';

  /// Tells every line a test could run is run.
  static const String noGapToTest =
      'The last coverage report shows no code a new test could run.';

  /// The `Unused code` text.
  static const String unusedCode = 'Unused code';

  /// The `Entry points` text.
  static const String entryPoints = 'Entry points';

  /// The `Widgets no test pumps` text.
  static const String widgetsNoTestPumps = 'Widgets no test pumps';

  /// The `Write Widget Tests` text.
  static const String writeWidgetTests = 'Write Widget Tests';

  /// The `Code no test runs` text.
  static const String codeNoTestRuns = 'Code no test runs';

  /// The `📊 Test Structure Analysis:` text.
  static const String testStructureAnalysis = '📊 Test Structure Analysis:';

  /// The `Test files found: {testFilesCount} ({unitTestsCount} unit…` text, given its values.
  static String testFilesFound(
    int testFilesCount,
    int unitTestsCount,
    int widgetTestsCount,
  ) =>
      'Test files found: $testFilesCount ($unitTestsCount unit, '
      '$widgetTestsCount widget)';

  /// The `Valid test files:` text.
  static const String validTestFiles = 'Valid test files:';

  /// The `✓ Integration tests directory found` text.
  static const String integrationTestsDirectoryFound =
      '✓ Integration tests directory found';

  /// The `ℹ️ Consider adding integration_test/ directory for end-to…` text.
  static const String considerAddingIntegrationTestDirectory =
      'ℹ️ Consider adding integration_test/ directory for end-to-end '
      'tests';

  /// The `Wrote tests for {widgets} in {files}: Refresh to measure…` text, given its values.
  static String wroteTestsForWidgetsInFiles(String widgets, String files) =>
      'Wrote tests for $widgets in $files: Refresh to measure them.';

  /// The `Skipped {skipped}.` text, given its values.
  static String skippedSkipped(String skipped) => 'Skipped $skipped.';

  /// The `Didn't compile: {failed}.` text, given its values.
  static String didntCompileFailed(String failed) => "Didn't compile: $failed.";

  /// The `No report` text.
  static const String noReport = 'No report';

  /// The `{linesHit} of {lines} ran` text, given its values.
  static String linesHitOfLinesRan(String linesHit, String lines) =>
      '$linesHit of $lines ran';

  /// The `Branches: {branchPercent}%, {branchesHit} of {branchesFou…` text, given its values.
  static String branchesEntered(
    int branchPercent,
    String branchesHit,
    String branchesFound,
  ) =>
      'Branches: $branchPercent%, $branchesHit of $branchesFound '
      'entered';

  /// The `Measured {whenValue} by Run All Tests` text, given its values.
  static String measuredByRunAllTests(String whenValue) =>
      'Measured $whenValue by Run All Tests';

  /// The `{places} left out by coverage:ignore comments` text, given its values.
  static String placesLeftOutByCoverageIgnore(String places) =>
      '$places left out by coverage:ignore comments';

  /// The `Reading the coverage report…` text.
  static const String readingTheCoverageReport = 'Reading the coverage report…';

  /// The `Path to 100%` text.
  static const String pathToFullCoverage = 'Path to 100%';

  /// The `Each step closes a kind of gap, the cheapest first, leadi…` text.
  static const String eachStepClosesAKind =
      'Each step closes a kind of gap, the cheapest first, leading to '
      'the coverage beside it. Tap a step to list its gaps.';

  /// The `Files` text.
  static const String files = 'Files';

  /// The `Changed since measured` text.
  static const String changedSinceMeasured = 'Changed since measured';

  /// The `Not loaded by any test run` text.
  static const String notLoadedByAnyTest = 'Not loaded by any test run';

  /// The `Never run: lines {ranges}` text, given its values.
  static String neverRunLinesRanges(String ranges) =>
      'Never run: lines $ranges';

  /// The `Tests are already running` text.
  static const String testsAreAlreadyRunning = 'Tests are already running';

  /// The `Running flutter test{value}` text, given its values.
  static String runningFlutterTestValue(String value) =>
      'Running flutter test$value';

  /// The `Tests failed with exit code {exitCode}` text, given its values.
  static String testsFailedWithExitCodeExitCode(int exitCode) =>
      AppStrings.failedWithExitCode(AppStrings.tests, exitCode);

  /// The `Test error:` text.
  static const String testError = 'Test error: ';

  /// The `Some tests failed` text.
  static const String someTestsFailed = 'Some tests failed';

  /// The `Wraps {names} in coverage:ignore comments, so coverage re…` text, given its values.
  static String wrapsNamesInCoverageIgnoreComments(String names) =>
      'Wraps $names in coverage:ignore comments, so coverage reports '
      'leave them out: only the running app calls an entry point.';

  /// The `Writes a test pumping each widget of {files} no test impo…` text, given its values.
  static String writesATestPumpingEachWidget(String files) =>
      "Writes a test pumping each widget of $files no test imports, "
      "built with sample arguments as its preview is, checking it "
      "builds. The tests go in each file's mirror under test/.";

  /// The `No matching test files found under test/` text.
  static const String noMatchingTestFilesFound =
      'No matching test files found under test/';

  /// The `with coverage` text.
  static const String withCoverage = ' with coverage';

  /// The `Writing widget tests` text.
  static const String writingWidgetTests = 'Writing widget tests';

  /// The `Non-test files in test/:` text.
  static const String nonTestFilesInTest = 'Non-test files in test/:';
}
