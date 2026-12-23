import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/output_entries.dart';
import 'package:fide/models/output_log.dart';
import 'package:flutter_test/flutter_test.dart';

/// The empty log with the lines [write] adds.
OutputLog _logOf(void Function(OutputLogChange change) write) {
  final change = OutputLogChange();
  write(change);
  return OutputLog.empty.apply(change);
}

void main() {
  test('keeps each line followed by a newline', () {
    final log = _logOf(
      (change) => change
        ..addOutput('one')
        ..addOutput('two\nthree')
        ..addError(''),
    );

    expect(log.output, 'one\ntwo\nthree\n');
    expect(log.errors, '\n');
  });

  test('its errors include those an entry tells on stdout, in order', () {
    // xcodebuild prints its errors on stdout, BUILD FAILED on stderr
    final log = _logOf(
      (change) => change
        ..addOutput('Building…')
        ..addOutput('macos/Runner.xcodeproj: error: No Accounts: Add one.')
        ..addOutput('note: Run script build phase runs every build')
        ..addError('** BUILD FAILED **'),
    );

    expect(
      log.errors,
      'macos/Runner.xcodeproj: error: No Accounts: Add one.\n'
      '** BUILD FAILED **\n',
    );
  });

  test('keeps only the newest lines and says how many were dropped', () {
    const extra = 3;
    var log = OutputLog.empty;
    for (var i = 0; i < AppMetric.outputLogMaxLines + extra; i++) {
      log = log.apply(OutputLogChange()..addOutput('line $i'));
    }

    final lines = log.text.split('\n');
    expect(lines.first, '… $extra earlier lines dropped');
    expect(lines[1], 'line $extra');
    // The marker, the kept lines and the empty text after the last newline
    expect(lines, hasLength(AppMetric.outputLogMaxLines + 2));
  });

  test('drops the oldest lines of one change beyond the cap', () {
    const extra = 2;
    final log = _logOf((change) {
      for (var i = 0; i < AppMetric.outputLogMaxLines + extra; i++) {
        change.addOutput('line $i');
      }
    });

    expect(log.dropped, extra);
    expect(log.text.split('\n')[1], 'line $extra');
  });

  test('keeps output and errors in the order they came', () {
    final log = _logOf(
      (change) => change
        ..addOutput('one')
        ..addError('two')
        ..addOutput('three'),
    );

    expect(log.text, 'one\ntwo\nthree\n');
    expect(log.errorLines, {1});
    expect(log.output, 'one\nthree\n');
    expect(log.errors, 'two\n');
  });

  test('counts the dropped lines marker among the lines', () {
    final log = _logOf((change) {
      for (var i = 0; i < AppMetric.outputLogMaxLines; i++) {
        change.addOutput('line $i');
      }
      change.addError('failed');
    });

    final lines = log.text.split('\n');
    expect(log.errorLines, {lines.indexOf('failed')});
  });

  test('a failure line marks the run failed until cleared', () {
    final warned = _logOf((change) => change.addError('warning'));
    expect(warned.failed, isFalse);

    final failed = warned.apply(OutputLogChange()..addFailure('✗ failed'));
    expect(failed.failed, isTrue);
    expect(failed.errors, 'warning\n✗ failed\n');

    final cleared = failed.apply(OutputLogChange()..clear());
    expect(cleared.failed, isFalse);
    expect(cleared.isEmpty, isTrue);
  });

  test('a change leaves the log it applies to as it was', () {
    final log = _logOf((change) => change.addOutput('one'));
    final first = log.output;

    final next = log.apply(OutputLogChange()..addOutput('two'));

    expect(identical(log.output, first), isTrue);
    expect(log.output, 'one\n');
    expect(next.output, 'one\ntwo\n');
  });

  test('clear forgets the lines and the dropped count', () {
    final full = _logOf((change) {
      for (var i = 0; i <= AppMetric.outputLogMaxLines; i++) {
        change.addOutput('line $i');
      }
    });

    final fresh = full.apply(
      OutputLogChange()
        ..clear()
        ..addOutput('fresh'),
    );

    expect(fresh.output, 'fresh\n');
    expect(fresh.dropped, 0);
    expect(fresh.errors, isEmpty);
  });

  test('its lines and entries are those of its text', () {
    final log = _logOf((change) {
      for (var i = 0; i <= AppMetric.outputLogMaxLines; i++) {
        change.addOutput('line $i');
      }
      change.addError('boom');
    });

    final lines = log.text.split('\n')..removeLast();
    expect(log.lines, lines);
    final whole = OutputEntries.of(lines, errorLines: log.errorLines);
    expect(log.entries.severities, whole.severities);
    expect(log.entries.starts, whole.starts);
    expect(log.hasErrorEntries, isTrue);
    expect(log.errorEntries, 'boom\n');
  });
}
