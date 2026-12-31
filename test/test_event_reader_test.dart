import 'package:fide/models/output_entries.dart';
import 'package:fide/models/output_severity.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_event_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_run_events.dart';

void main() {
  const root = '/project';
  const cart = '$root/test/cart_test.dart';
  late List<String> printed;
  late List<String> errors;
  late TestEventReader reader;

  setUp(() {
    printed = [];
    errors = [];
    reader = TestEventReader(
      root,
      BuildOutput(onOutput: printed.add, onError: errors.add),
    );
  });

  /// Has [reader] read [events].
  void read(List<String> events) => events.forEach(reader.add);

  test('counts the tests as they end, telling the one running', () {
    read(cartRunEvents(root, isRunning: true));

    final results = reader.results;
    expect((results.passed, results.failed, results.skipped), (1, 1, 0));
    expect((results.filesDone, results.fileCount), (0, 1));
    expect(results.running, 'cart_test.dart · cart later');

    reader.add(doneEvent(4, skipped: true));

    expect(reader.results.skipped, 1);
    expect(reader.results.progress, 1);
    expect(reader.results.running, isNull);
    expect(reader.results.files.single.tone, StatusTone.error);
  });

  test('tells why a test failed and where it is, its output one error', () {
    read(cartRunEvents(root));

    final failure = reader.results.failures.single;
    expect(failure.name, 'cart bad');
    expect(failure.location, const SourceLocation(cart, cartFailureLine));
    expect(failure.reason, 'Expected: <2>\n  Actual: <1>');
    expect(printed, isEmpty, reason: 'no line per test');
    final lines = errors.single.split('\n');
    expect(lines.first, 'cart bad (test/cart_test.dart:7)');
    final entries = OutputEntries.of(lines, errorLines: {0});
    expect(entries.countOf(OutputSeverity.error), 1);
  });

  test('a widget test failing tells what its framed report says', () {
    read([
      suiteEvent(0, cart),
      groupEvent(suite: 0, tests: 1),
      testEvent(2, 'shows it', suite: 0, line: 174, rootLine: 9),
      printEvent(2, 'hello'),
      printEvent(
        2,
        '══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══\n'
        'The following TestFailure was thrown running a test:\n'
        'Expected: exactly one matching candidate\n'
        '   Which: means none were found\n'
        '\n'
        'When the exception was thrown, this was the stack:\n'
        '#4 main\n'
        '══════',
      ),
      errorEvent(2, 'Test failed. See exception logs above.\nIt was: shows it'),
      doneEvent(2, result: 'error'),
    ]);

    final failure = reader.results.failures.single;
    expect(
      failure.reason,
      'Expected: exactly one matching candidate\n'
      '   Which: means none were found',
    );
    expect(failure.location.line, 9, reason: 'where its file calls it');
    expect(failure.details, contains('#4 main'));
    expect(printed, ['hello']);
  });

  test('a file that does not load is one failure, whatever it tells after, '
      'and what the compiler prints goes to the output', () {
    read([
      suiteEvent(0, cart),
      loadingEvent(1, suite: 0),
      allSuitesEvent(1),
      "test/cart_test.dart:1:8: Error: No such file",
      errorEvent(1, 'Failed to load'),
      doneEvent(1, result: 'error'),
      errorEvent(1, 'The Dart compiler exited unexpectedly.'),
    ]);

    final results = reader.results;
    expect(results.failures.single.name, 'Does not load');
    expect(results.failedFiles, {cart});
    expect(results.filesDone, 1);
    expect(printed, ['test/cart_test.dart:1:8: Error: No such file']);
  });

  test('the coverage harness counts only when it does not load', () {
    read([
      suiteEvent(0, cart),
      suiteEvent(1, CoverageHarness.pathIn(root)),
      loadingEvent(5, suite: 1),
      allSuitesEvent(2),
    ]);
    expect(reader.results.fileCount, 1);
    expect(reader.results.files, hasLength(1));

    reader.add(errorEvent(5, 'Failed to load'));

    expect(reader.results.fileCount, 2);
    expect(reader.results.failed, 1);
  });

  test('set-up and tear-down are no tests', () {
    read([
      suiteEvent(0, cart),
      groupEvent(suite: 0, tests: 1),
      testEvent(2, '(setUpAll)', suite: 0),
      doneEvent(2, hidden: true),
      testEvent(3, 'ok', suite: 0),
      doneEvent(3, time: 1500),
    ]);

    final file = reader.results.files.single;
    expect((file.tests, file.isDone), (1, true));
    expect(file.took, const Duration(milliseconds: 1500));
    expect(file.tone, StatusTone.success);
  });
}
