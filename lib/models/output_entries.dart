import 'package:fide/models/output_severity.dart';

/// The entries of command output, each a line starting something (a step,
/// an error, a warning) with the lines continuing it, such as a compile
/// error's code and `^` marker or a failed test's stack trace; each line
/// with its entry's [OutputSeverity].
///
/// Told from the text alone, as Flutter's tools print it, and the lines
/// that came on stderr: those are errors, unless they say they are
/// warnings, as Xcode's do. Each line is read once, as it comes
/// ([appended]): streaming output reads only its new lines.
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

  /// The entries of no line.
  static final OutputEntries empty = OutputEntries._(const [], const []);

  /// The severity of each line, its entry's.
  final List<OutputSeverity> severities;

  /// The index of the first line of each entry, in order.
  final List<int> starts;

  /// Whether the last line read is inside a framed report, which the
  /// lines [appended] continue.
  final bool _inFrame;

  /// How many entries are of each severity, counted once.
  late final Map<OutputSeverity, int> _counts = () {
    final counts = <OutputSeverity, int>{};
    for (final start in starts) {
      counts.update(severities[start], (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }();

  OutputEntries._(this.severities, this.starts, {this._inFrame = false});

  /// The entries of [lines], those at [errorLines] having come on stderr.
  factory OutputEntries.of(
    List<String> lines, {
    Set<int> errorLines = const {},
  }) => empty.appended(lines, errorLines: errorLines);

  /// How many entries are of [severity].
  int countOf(OutputSeverity severity) => _counts[severity] ?? 0;

  /// These entries followed by those of [lines], read as they continue
  /// the last line read, the lines at [errorLines] (counted in [lines])
  /// having come on stderr; the lines already read are not read again.
  OutputEntries appended(List<String> lines, {Set<int> errorLines = const {}}) {
    if (lines.isEmpty) return this;
    final severities = [...this.severities];
    final starts = [...this.starts];
    var inFrame = _inFrame;
    var severity = severities.lastOrNull ?? OutputSeverity.info;
    for (final (index, line) in lines.indexed) {
      final continues =
          starts.isNotEmpty &&
          (inFrame ||
              (_continuation.hasMatch(line) && !_finding.hasMatch(line)));
      if (inFrame && _frameEnd.hasMatch(line)) inFrame = false;
      if (!continues) {
        starts.add(severities.length);
        severity = _severityOf(line, fromStderr: errorLines.contains(index));
        inFrame = line.startsWith(_frameStart);
      }
      severities.add(severity);
    }
    return OutputEntries._(
      List.unmodifiable(severities),
      List.unmodifiable(starts),
      inFrame: inFrame,
    );
  }

  /// These entries after one more line, first, an entry of its own, such
  /// as a note heading them.
  OutputEntries afterLine() => OutputEntries._(
    List.unmodifiable([OutputSeverity.info, ...severities]),
    List.unmodifiable([0, for (final start in starts) start + 1]),
    inFrame: _inFrame,
  );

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

  /// These entries without their first [count] lines; the line left
  /// first, when it continued an entry, starts it, keeping its severity.
  OutputEntries withoutFirst(int count) {
    if (count <= 0) return this;
    final starts = [
      for (final start in this.starts)
        if (start >= count) start - count,
    ];
    final severities = count < this.severities.length
        ? this.severities.sublist(count)
        : const <OutputSeverity>[];
    if (severities.isNotEmpty && starts.firstOrNull != 0) starts.insert(0, 0);
    return OutputEntries._(
      List.unmodifiable(severities),
      List.unmodifiable(starts),
      inFrame: _inFrame,
    );
  }

  /// The severity of an entry starting with [line].
  static OutputSeverity _severityOf(String line, {required bool fromStderr}) {
    if (_warning.hasMatch(line)) return OutputSeverity.warning;
    if (fromStderr || _error.hasMatch(line)) return OutputSeverity.error;
    return OutputSeverity.info;
  }
}
