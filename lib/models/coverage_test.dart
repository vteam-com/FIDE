import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/code_mutation.dart';
import 'package:fide/models/lcov_record.dart';

/// What writing a test for a coverage gap came to: the test file to write
/// when a test proved to run lines the gap holds, else why there is none.
class CoverageTest {
  /// The test file at [path] and its new [content], whose new tests pass
  /// and run [linesRun] of the [linesAsked] lines never run, all they ran
  /// being [records], but don't notice the changes [unnoticed].
  const CoverageTest.proven({
    required String this.path,
    required String this.content,
    required this.linesRun,
    required this.linesAsked,
    this.unnoticed = const [],
    this.records = const [],
  }) : reason = '',
       isElsewhere = false;

  /// No test, for [reason]; [isElsewhere] when the lines are for other
  /// systems.
  const CoverageTest.none(this.reason, {this.isElsewhere = false})
    : path = null,
      content = null,
      unnoticed = const [],
      records = const [],
      linesRun = 0,
      linesAsked = 0;

  /// The test file's new text; null without a test.
  final String? content;

  /// Whether there is none as only other systems run the lines, so
  /// nothing was asked of the AI.
  final bool isElsewhere;

  /// How many of the gap's lines a test can run here.
  final int linesAsked;

  /// How many of them the new tests run, as measured.
  final int linesRun;

  /// The test file's absolute path; null without a test.
  final String? path;

  /// Why there is no test; empty when there is one.
  final String reason;

  /// What the new tests ran of each file, to add to the coverage report.
  final List<LcovRecord> records;

  /// The changes to the code after which the new tests still pass.
  final List<CodeMutation> unnoticed;

  /// The files to write, text by absolute path; none without a test.
  Map<String, String> get contents => {
    if ((path, content) case (final path?, final content?)) path: content,
  };

  /// One line for the user.
  String get summary => path == null
      ? reason
      : [
          TestStrings.testRunsLines(linesRun, linesAsked),
          if (unnoticed.firstOrNull case final missed?)
            TestStrings.testMisses(missed.line, missed.before, missed.after),
        ].join(' ');
}
