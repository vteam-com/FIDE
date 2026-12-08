import 'package:fide/models/output_severity.dart';

/// The entries of command output, each a line starting something (a step,
/// an error, a warning) with the lines continuing it, such as a compile
/// error's code and `^` marker or a failed test's stack trace; each line
/// with its entry's [OutputSeverity].
///
/// Told from the text alone, as Flutter's tools print it, and the lines
/// that came on stderr: those are errors, unless they say they are
/// warnings, as Xcode's do.
class OutputEntries {
  /// A line saying it is a warning: `warning:` (Xcode, the analyzer),
  /// `Warning:` (pub, Flutter), `WARNING`, or a `dart analyze` finding.
  static final RegExp _warning = RegExp(
    r'(?:^|\s)[Ww]arning:|\bWARNING\b|^\s*warning [-•] ',
  );

  /// A line saying it is an error: a compile error (`Error:`), a failed
  /// test (`[E]`, `EXCEPTION CAUGHT`), the list of failing tests, a failed
  /// step or an exception, or a `dart analyze` finding.
  static final RegExp _error = RegExp(
    r'[Ee]rror:|\bERROR\b|\[E\]\s*$|^\s*error [-•] |EXCEPTION CAUGHT'
    r'|^Failing tests:|\bFAILED\b|^\s*\w*Exception\b',
  );

  /// A `dart analyze` finding: indented, yet an entry of its own.
  static final RegExp _finding = RegExp(r'^\s*(?:error|warning|info) [-•] ');

  /// A line continuing the entry above: indented, empty, or a stack frame.
  static final RegExp _continuation = RegExp(
    r'^(?:\s|$|#\d+\s|<asynchronous suspension>|\(elided )',
  );

  /// The first line of the framed report of a test framework exception,
  /// which runs to [_frameEnd].
  static const String _frameStart = '══╡';

  /// The last line of a framed report.
  static final RegExp _frameEnd = RegExp(r'^═+$');

  /// The severity of each line, its entry's.
  final List<OutputSeverity> severities;

  /// The index of the first line of each entry, in order.
  final List<int> starts;

  const OutputEntries._(this.severities, this.starts);

  /// The entries of [lines], those at [errorLines] having come on stderr.
  factory OutputEntries.of(
    List<String> lines, {
    Set<int> errorLines = const {},
  }) {
    final severities = <OutputSeverity>[];
    final starts = <int>[];
    var inFrame = false;
    var severity = OutputSeverity.info;
    for (final (index, line) in lines.indexed) {
      final continues =
          starts.isNotEmpty &&
          (inFrame ||
              (_continuation.hasMatch(line) && !_finding.hasMatch(line)));
      if (inFrame && _frameEnd.hasMatch(line)) inFrame = false;
      if (!continues) {
        starts.add(index);
        severity = _severityOf(line, fromStderr: errorLines.contains(index));
        inFrame = line.startsWith(_frameStart);
      }
      severities.add(severity);
    }
    return OutputEntries._(severities, starts);
  }

  /// How many entries are of [severity].
  int countOf(OutputSeverity severity) =>
      starts.where((start) => severities[start] == severity).length;

  /// The lines of each entry of [severity], from its first line to the one
  /// after its last.
  List<({int start, int end})> rangesOf(OutputSeverity severity) => [
    for (final (index, start) in starts.indexed)
      if (severities[start] == severity)
        (
          start: start,
          end: index + 1 < starts.length
              ? starts[index + 1]
              : severities.length,
        ),
  ];

  /// The severity of an entry starting with [line].
  static OutputSeverity _severityOf(String line, {required bool fromStderr}) {
    if (_warning.hasMatch(line)) return OutputSeverity.warning;
    if (fromStderr || _error.hasMatch(line)) return OutputSeverity.error;
    return OutputSeverity.info;
  }
}
