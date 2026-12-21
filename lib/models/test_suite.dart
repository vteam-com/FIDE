import 'package:fide/constants/app_strings.dart';

/// The tests of a Flutter project, sorted by kind, as relative paths.
class TestSuite {
  /// `_test.dart` files under `test/` without widget tests.
  final List<String> unitTests;

  /// `_test.dart` files under `test/` that call `testWidgets`.
  final List<String> widgetTests;

  /// Files under `test/` that are not tests (helpers, fixtures...).
  final List<String> otherFiles;

  /// Whether the project has an `integration_test/` folder.
  final bool hasIntegrationTests;

  /// Creates a suite from its sorted files.
  const TestSuite({
    this.unitTests = const [],
    this.widgetTests = const [],
    this.otherFiles = const [],
    this.hasIntegrationTests = false,
  });

  /// Every test file, unit tests first.
  List<String> get testFiles => [...unitTests, ...widgetTests];

  /// The suite's structure, one line each, for an output log.
  List<String> get reportLines => [
    TestStrings.testStructureAnalysis,
    TestStrings.testFilesFound(
      testFiles.length,
      unitTests.length,
      widgetTests.length,
    ),
    if (testFiles.isNotEmpty) ...[
      TestStrings.validTestFiles,
      for (final file in testFiles) '  ✓ $file',
    ],
    if (otherFiles.isNotEmpty) ...[
      TestStrings.nonTestFilesInTest,
      for (final file in otherFiles) '  ⚠️ $file',
    ],
    hasIntegrationTests
        ? TestStrings.integrationTestsDirectoryFound
        : TestStrings.considerAddingIntegrationTestDirectory,
  ];
}
