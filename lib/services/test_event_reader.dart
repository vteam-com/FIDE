import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/test_failure.dart';
import 'package:fide/models/test_file_result.dart';
import 'package:fide/models/test_results.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:path/path.dart' as p;

/// Told each event of a test run, once [TestEventReader] read it.
typedef TestEventListener = void Function(TestEventReader events);

/// Reads the events `flutter test --reporter=json` prints, one JSON object
/// per line, into the run's [TestResults], and hands the output only what
/// a person reads: what the tests print, and why each failure failed, never
/// a line per test.
///
/// The coverage harness, no test of the project's, counts only when it
/// doesn't load, as a library then doesn't compile.
class TestEventReader {
  /// Creates the reader of a run in the project at [_projectPath], what
  /// people read going to [_output].
  TestEventReader(this._projectPath, this._output);

  /// How a widget test ends whose exception was printed before.
  static const String _seeAbove = 'See exception logs above';

  /// The first line of the framed report of an exception.
  static const String _frameStart = '══╡';

  /// The line of a framed report saying what was thrown, before it.
  static const String _frameIntro = 'The following ';

  final String _projectPath;

  final BuildOutput _output;

  final List<TestFailure> _failures = [];

  /// The test files, by the id of their suite.
  final Map<int, _Suite> _suites = {};

  /// The tests started and not ended, by id.
  final Map<int, _Test> _tests = {};

  int _fileCount = 0;

  /// The results so far.
  TestResults get results {
    final shown = _suites.values.where((suite) => suite.isShown).toList();
    final hidden = _suites.length - shown.length;
    final running = _tests.values.where((test) => !test.isLoading).lastOrNull;
    return TestResults(
      files: [for (final suite in shown) suite.result],
      failures: List.unmodifiable(_failures),
      fileCount: _fileCount == 0 ? 0 : _fileCount - hidden,
      running: running == null
          ? null
          : [
              p.basename(running.suite.path),
              running.name,
            ].join(AppStrings.factSeparator),
    );
  }

  /// Reads [line], an event, or anything else the command prints, such as
  /// a compile error, which goes to the output as it is.
  void add(String line) {
    final event = jsonMapOf(line);
    switch (event?['type']) {
      case 'suite':
        final {'id': int id, 'path': String path} = event!['suite'] as Map;
        _suites[id] = _Suite(
          path,
          isShown: !CoverageHarness.isHarness(_projectPath, path),
        );
      case 'allSuites':
        _fileCount = event!['count'] as int;
      case 'group':
        _addGroup(event!['group'] as Map, event['time'] as int);
      case 'testStart':
        _start(event!['test'] as Map);
      case 'print':
        _addPrint(event!['testID'] as int, event['message'] as String);
      case 'error':
        _addError(event!);
      case 'testDone':
        _end(event!);
      case 'start' || 'done' || 'debug':
        break;
      default:
        _output.onOutput(line);
    }
  }

  /// Notes how many tests a file holds, as its outermost [group] tells
  /// once it loaded, at [time], in milliseconds.
  void _addGroup(Map<dynamic, dynamic> group, int time) {
    if (group['parentID'] != null) return;
    _suites[group['suiteID']]
      ?..testCount = group['testCount'] as int
      ..startedAt = time;
  }

  /// Starts [test], one of its file or the loading of it.
  void _start(Map<dynamic, dynamic> test) {
    final suite = _suites[test['suiteID']];
    if (suite == null) return;
    _tests[test['id'] as int] = _Test(
      test['name'] as String,
      suite,
      // Its own line, else where the file called what declares it
      line: (test['root_line'] ?? test['line']) as int? ?? 1,
      isLoading: (test['groupIDs'] as List).isEmpty,
    );
  }

  /// Shows [message] the test [id] printed, unless it is the framed report
  /// of the exception about to fail it, told with the failure.
  void _addPrint(int id, String message) {
    final test = _tests[id];
    if (test != null && message.startsWith(_frameStart)) {
      test.framed = message;
    } else {
      _output.onOutput(message);
    }
  }

  /// Fails the test the [event] is about, once: what it throws after that
  /// only follows from it.
  void _addError(Map<String, dynamic> event) {
    final test = _tests[event['testID']];
    if (test == null || test.hasFailed) return;
    test.hasFailed = true;
    final suite = test.suite
      ..failed += 1
      ..isShown = true;
    final error = (event['error'] as String).trim();
    final framed = error.contains(_seeAbove) ? test.framed : null;
    final failure = TestFailure(
      name: test.isLoading ? TestStrings.doesNotLoad : test.name,
      location: SourceLocation(suite.path, test.line),
      reason: framed == null ? error : _reasonIn(framed),
      details:
          framed ?? '$error\n${(event['stackTrace'] as String).trim()}'.trim(),
    );
    _failures.add(failure);
    final place = failure.location.shownIn(_projectPath);
    // Indented, its lines read as one entry of the output
    _output.onError(
      [
        '${failure.name} ($place)',
        for (final line in failure.details.split('\n')) '  $line',
      ].join('\n'),
    );
  }

  /// Ends the test the [event] is about.
  void _end(Map<String, dynamic> event) {
    final test = _tests.remove(event['testID']);
    if (test == null) return;
    final suite = test.suite..endedAt = event['time'] as int;
    if (test.isLoading) {
      suite.hasLoaded = !test.hasFailed;
      return;
    }
    // A setUpAll or tearDownAll, no test of its own
    if (test.hasFailed || event['hidden'] == true) return;
    if (event['skipped'] == true) {
      suite.skipped++;
    } else {
      suite.passed++;
    }
  }

  /// What was thrown, in the framed report [text] of an exception: up to
  /// its first empty line, without the lines introducing it.
  static String _reasonIn(String text) => text
      .split('\n')
      .skip(1)
      .skipWhile((line) => line.startsWith(_frameIntro))
      .takeWhile((line) => line.trim().isNotEmpty)
      .join('\n');
}

/// A test file of a run, as its events tell it.
class _Suite {
  _Suite(this.path, {required this.isShown});

  /// The time its last test ended, in milliseconds since the run started.
  int endedAt = 0;

  /// How many of its tests failed.
  int failed = 0;

  /// Whether it loaded; null while it loads.
  bool? hasLoaded;

  /// Whether it is told among the files.
  bool isShown;

  /// How many of its tests passed.
  int passed = 0;

  /// The absolute path of the file.
  final String path;

  /// How many of its tests were skipped.
  int skipped = 0;

  /// The time its tests started, in milliseconds since the run started.
  int startedAt = 0;

  /// How many tests it holds; null until it loaded.
  int? testCount;

  /// Its result so far.
  TestFileResult get result {
    final count = testCount;
    return TestFileResult(
      path: path,
      passed: passed,
      failed: failed,
      skipped: skipped,
      isDone:
          hasLoaded == false ||
          count != null && passed + failed + skipped >= count,
      took: count == null || endedAt < startedAt
          ? Duration.zero
          : Duration(milliseconds: endedAt - startedAt),
    );
  }
}

/// A test running, or the loading of its file.
class _Test {
  _Test(this.name, this.suite, {required this.line, required this.isLoading});

  /// The framed report of the exception it printed; null without one.
  String? framed;

  /// Whether it failed.
  bool hasFailed = false;

  /// Whether it is the loading of its file.
  final bool isLoading;

  /// The 1-based line of its file it is declared on.
  final int line;

  /// Its name, its groups' first.
  final String name;

  /// The file holding it.
  final _Suite suite;
}
