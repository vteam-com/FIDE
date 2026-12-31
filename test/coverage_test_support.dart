import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/coverage_test_prover.dart';
import 'package:fide/services/coverage_test_writer.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/source_writer.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_code_formatter.dart';
import 'fake_dart_analyzer.dart';
import 'fake_source_writer.dart';
import 'test_files.dart';

// What the tests of Write Test share: a project with one line no test
// runs, the model's reply testing it, and a writer running no process.

/// The line of `Cart.total`'s body no test runs, in [writeCartProject].
const int cartGapLine = 3;

/// The system the fake writer's tests run on.
const String testSystem = 'macos';

/// The code of the cart file of [writeCartProject].
const String cartCode = '''
class Cart {
  int total() {
    return 0;
  }
}
''';

/// A model's reply holding a test of `Cart.total`.
const String cartTestReply = '''
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:shop/cart.dart';

void main() {
  test('an empty cart costs nothing', () {
    expect(Cart().total(), 0);
  });
}
```''';

/// An lcov report in which the cart's gap line ran [hits] times.
String cartLcov(int hits) => lcovOf('lib/cart.dart', {cartGapLine: hits});

/// An lcov report in which the lines of [source] ran as [hits] tells.
String lcovOf(String source, Map<int, int> hits) =>
    LcovRecord(path: source, lineHits: hits).toLcov(source);

/// Writes the coverage report of the project at [root], in which the lines
/// of [source] ran as [hits] tells.
void writeLcov(String root, String source, Map<int, int> hits) =>
    writeFile(ProjectPaths(root).coverageLcov, lcovOf(source, hits));

/// Writes a project at [root] whose `lib/cart.dart` holds [code], and
/// returns its coverage report, whose first gap holds [lines]; [otherGaps]
/// names others, each with its line.
CoverageReport writeCartProject(
  String root, {
  String code = cartCode,
  List<int> lines = const [cartGapLine],
  Map<String, int> otherGaps = const {},
}) {
  final cart = p.join(root, 'lib', 'cart.dart');
  writeFiles(root, {'pubspec.yaml': 'name: shop\n', 'lib/cart.dart': code});
  return CoverageReport(
    rootPath: root,
    measuredAt: DateTime(2026),
    files: [
      FileCoverage(
        path: cart,
        state: CoverageState.measured,
        lineHits: {
          for (final line in [...lines, ...otherGaps.values]) line: 0,
        },
        gaps: [
          CoverageGap(
            location: SourceLocation(cart, cartGapLine - 1),
            name: 'Cart.total',
            lines: lines,
            kind: CoverageGapKind.untested,
          ),
          for (final MapEntry(key: name, value: line) in otherGaps.entries)
            CoverageGap(
              location: SourceLocation(cart, line - 1),
              name: name,
              lines: [line],
              kind: CoverageGapKind.untested,
            ),
        ],
      ),
    ],
  );
}

/// The `flutter test` of a [fakeCoverageTestWriter]: it answers each run
/// with the next of [runs], its exit code then the report it writes, the
/// last one again once none is left.
class FakeCoverageBuilds extends FlutterBuildService {
  /// Creates the runs.
  FakeCoverageBuilds(this.runs) : super(const ProcessRunner());

  /// What is left to answer.
  final List<(int, String)> runs;

  /// The test files run, relative to the project.
  final List<String> ran = [];

  @override
  Future<int> test(
    String projectPath,
    BuildOutput output, {
    List<String> paths = const [],
    bool coverage = false,
    String? coveragePath,
    String? name,
    bool asEvents = false,
  }) async {
    ran.addAll(paths);
    final (exitCode, report) = runs.length > 1 ? runs.removeAt(0) : runs.single;
    if (exitCode != 0) output.onOutput('Expected: <1>');
    if (coveragePath != null) writeFile(coveragePath, report);
    return exitCode;
  }
}

/// A [CoverageTestWriter] asking [model], checking through [writer]
/// (anything compiles by default) and [analyzer] (clean by default) and
/// running the tests with [builds], by default one passing run of the cart's gap line.
CoverageTestWriter fakeCoverageTestWriter(
  ChatModel model, {
  SourceWriter? writer,
  FakeCoverageBuilds? builds,
  FakeDartAnalyzer? analyzer,
}) => CoverageTestWriter(
  model: model,
  prover: CoverageTestProver(
    writer: writer ?? FakeSourceWriter(const FakeCodeFormatter()),
    analyzer: analyzer ?? FakeDartAnalyzer.printing('No issues found!'),
    tests: TestRunner(
      builds ?? FakeCoverageBuilds([(0, cartLcov(1))]),
      const TestSuiteInspector(ProjectFileWalker()),
    ),
    files: diskReader,
  ),
  operatingSystem: testSystem,
);
