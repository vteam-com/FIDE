import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_runner.dart';
import 'package:flutter_test/flutter_test.dart';

/// A [TestRunner] running nothing: each run and report ends with
/// [exitCode], and what it was asked is kept.
class FakeTestRunner extends Fake implements TestRunner {
  /// Creates a runner whose runs end with [exitCode].
  FakeTestRunner({this.exitCode = 0});

  /// The one line the structure is reported in, when [exitCode] is 0.
  static const String structureLine = '2 test files';

  /// The exit code of every run and report.
  final int exitCode;

  /// The projects whose test structure was checked, in order.
  final List<String> checked = [];

  /// How many test runs started.
  int runs = 0;

  /// The tests the last run picked; null for every test, or before any run.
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
    checked.add(projectPath);
    if (exitCode == 0) output.onOutput(structureLine);
    return exitCode;
  }
}
