import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';

/// The tests the uncommitted changes of a project can break: those
/// reaching a changed file through their imports, or every one when a
/// change can't be followed that way.
class AffectedTests {
  /// Creates the outcome of following the [changed] files.
  const AffectedTests({
    this.changed = const [],
    this.tests = const [],
    this.untraced,
  });

  /// The changed files, relative to the project.
  final List<String> changed;

  /// The test files reaching a changed one, relative to the project,
  /// sorted; empty when [runsAll].
  final List<String> tests;

  /// A changed file whose effect imports don't tell, such as
  /// `pubspec.yaml` or an asset; null when every one was followed.
  final String? untraced;

  /// Whether every test must run, as one change can't be followed.
  bool get runsAll => untraced != null;

  /// Whether no test needs to run.
  bool get isEmpty => tests.isEmpty && !runsAll;

  /// What runs and why, one line each, for an output log.
  List<String> get reportLines => [
    if (changed.isEmpty)
      TestStrings.noUncommittedChanges
    else if (untraced case final file?)
      TestStrings.runningEveryTestFor(file)
    else if (tests.isEmpty)
      TestStrings.noTestReaches(changed.length.count(AppStrings.fileNoun))
    else ...[
      TestStrings.testFilesReach(
        tests.length.count(TestStrings.testFileNoun),
        changed.length.count(AppStrings.fileNoun),
      ),
      for (final test in tests) '  $test',
    ],
  ];
}
