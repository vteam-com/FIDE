import 'package:fide/models/output_entries.dart';
import 'package:fide/models/output_severity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// The text of each entry of [severity] in [text], whose [errorLines]
  /// came on stderr.
  List<String> entriesOf(
    String text,
    OutputSeverity severity, {
    Set<int> errorLines = const {},
  }) {
    final lines = text.split('\n');
    final entries = OutputEntries.of(lines, errorLines: errorLines);
    return [
      for (final (:start, :end) in entries.rangesOf(severity))
        lines.sublist(start, end).join('\n'),
    ];
  }

  // As `flutter test` prints a failing test and a test framework exception
  const failingTests = '''
00:00 +0: loading test/fail_test.dart
00:00 +0: passes
00:00 +1: fails
00:00 +1 -1: fails [E]
  Expected: <2>
    Actual: <1>

  test/fail_test.dart 5:23                            main.<fn>

00:00 +1 -1: throws
══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞═══════════
The following StateError was thrown running a test:
Bad state: boom

When the exception was thrown, this was the stack:
#0      main.<anonymous closure> (file:///demo/test/fail_test.dart:6:43)
<asynchronous suspension>
(elided one frame from package:stack_trace)

The test description was:
  throws
═══════════════════════════════════════════════════════════
00:00 +1 -2: throws [E]
  Test failed. See exception logs above.

00:00 +1 -2: Some tests failed.

Failing tests:
  test/fail_test.dart: fails
  test/fail_test.dart: throws''';

  test('keeps a failed test with its expectation and stack', () {
    final errors = entriesOf(failingTests, OutputSeverity.error);

    expect(errors, hasLength(4));
    expect(errors[0], startsWith('00:00 +1 -1: fails [E]\n  Expected: <2>'));
    expect(errors[0], contains('main.<fn>'));
    expect(errors[1], startsWith('══╡ EXCEPTION CAUGHT'));
    expect(errors[1], contains('Bad state: boom'));
    expect(errors[1], endsWith('═══'));
    expect(errors[2], startsWith('00:00 +1 -2: throws [E]'));
    expect(
      errors[3],
      'Failing tests:\n  test/fail_test.dart: fails\n'
      '  test/fail_test.dart: throws',
    );
  });

  test('passing tests and the summary are not errors', () {
    final lines = failingTests.split('\n');
    final entries = OutputEntries.of(lines);

    expect(
      entries.severities[lines.indexOf('00:00 +0: passes')],
      OutputSeverity.info,
    );
    expect(
      entries.severities[lines.indexOf('00:00 +1 -2: Some tests failed.')],
      OutputSeverity.info,
    );
  });

  test('keeps a compile error with its code and marker', () {
    const build = '''
Building macOS application...
lib/main.dart:5:9: Error: 'Foo' isn't a type.
  final Foo x = 1;
        ^^^
lib/main.dart:6:3: Error: Method not found: 'undefinedCall'.
  undefinedCall();
  ^^^^^^^^^^^^^
warning: Run script build phase 'Run Script' will be run during every build
** BUILD FAILED **''';
    // Everything but the first line came on stderr
    final stderr = {for (var i = 1; i < build.split('\n').length; i++) i};

    expect(entriesOf(build, OutputSeverity.error, errorLines: stderr), [
      "lib/main.dart:5:9: Error: 'Foo' isn't a type.\n"
          '  final Foo x = 1;\n'
          '        ^^^',
      "lib/main.dart:6:3: Error: Method not found: 'undefinedCall'.\n"
          '  undefinedCall();\n'
          '  ^^^^^^^^^^^^^',
      '** BUILD FAILED **',
    ]);
    // A warning on stderr is a warning
    expect(entriesOf(build, OutputSeverity.warning, errorLines: stderr), [
      "warning: Run script build phase 'Run Script' will be run during every "
          'build',
    ]);
  });

  test('each dart analyze finding is an entry of its own', () {
    const analysis = '''
Analyzing app...
  error - lib/a.dart:1:2 - Undefined name 'x'. - undefined_identifier
  warning - lib/b.dart:3:4 - Unused import. - unused_import
   info - lib/c.dart:5:6 - Sort members. - sort_constructors_first
3 issues found.''';

    expect(entriesOf(analysis, OutputSeverity.error), hasLength(1));
    expect(entriesOf(analysis, OutputSeverity.warning), hasLength(1));
    expect(
      OutputEntries.of(analysis.split('\n')).countOf(OutputSeverity.info),
      3,
    );
  });

  test('lines appended in parts read as the whole text', () {
    final lines = failingTests.split('\n');
    final whole = OutputEntries.of(lines, errorLines: {3});
    var parts = OutputEntries.empty;
    // Cut inside the framed report, so the frame continues across parts
    for (final (start, end) in [(0, 3), (3, 11), (11, lines.length)]) {
      parts = parts.appended(
        lines.sublist(start, end),
        errorLines: {
          for (var index = start; index < end; index++)
            if (index == 3) index - start,
        },
      );
    }

    expect(parts.severities, whole.severities);
    expect(parts.starts, whole.starts);
  });

  test('a line left first once the head is dropped starts its entry', () {
    final lines = failingTests.split('\n');
    final entries = OutputEntries.of(lines);
    // Line 4 continues the failed test's entry
    final kept = entries.withoutFirst(4);

    expect(kept.starts.first, 0);
    expect(kept.severities, entries.severities.sublist(4));
    expect(kept.severities.first, OutputSeverity.error);
  });
}
