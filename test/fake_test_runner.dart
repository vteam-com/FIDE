import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_event_reader.dart';
import 'package:fide/services/test_runner.dart';
import 'package:flutter_test/flutter_test.dart';

/// A [TestRunner] running nothing: each run and report ends with
/// [exitCode], and what it was asked is kept.
class FakeTestRunner extends Fake implements TestRunner {
  /// Creates a runner whose runs end with [exitCode].
  FakeTestRunner({this.exitCode = 0, this.events = const []});

  /// The one line the structure is reported in, when [exitCode] is 0.
  static const String structureLine = '2 test files';

  /// The events each run prints, as `flutter test --reporter=json` does.
  final List<String> events;

  /// The exit code of every run and report.
  final int exitCode;

  /// The projects whose test structure was checked, in order.
  final List<String> checked = [];

  /// How many test runs started.
  int runs = 0;

  /// The test files each run of what changed was given, in order.
  final List<List<String>> changedRuns = [];

  /// The changed files the last such run was given, absolute.
  List<String> changed = const [];

  /// The tests the last run picked; null for every test, or before any run.
  TestSelection? selection;

  @override
  Future<int> run(
    String projectPath,
    BuildOutput output, {
    TestSelection? select,
    TestEventListener? onEvent,
  }) async {
    runs++;
    selection = select;
    final reader = TestEventReader(projectPath, output);
    for (final event in events) {
      reader.add(event);
      onEvent?.call(reader);
    }
    return exitCode;
  }

  @override
  Future<int> runChanged(
    String projectPath,
    BuildOutput output, {
    required List<String> tests,
    required List<String> changed,
    TestEventListener? onEvent,
  }) async {
    changedRuns.add(tests);
    this.changed = changed;
    return exitCode;
  }

  @override
  Future<int> reportStructure(String projectPath, BuildOutput output) async {
    checked.add(projectPath);
    if (exitCode == 0) output.onOutput(structureLine);
    return exitCode;
  }
}
