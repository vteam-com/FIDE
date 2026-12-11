part of 'output_log.dart';

/// The lines written to an [OutputLog] since it was last replaced, which
/// [OutputLog.apply] makes a new log of: a command writes here as its
/// output comes, and the log shown is replaced at most every publication.
class OutputLogChange {
  /// Whether the log is emptied before the lines are appended.
  bool _clears = false;

  /// Whether the lines close a failed run.
  bool _fails = false;

  /// The lines to append, in the order they came.
  final List<OutputLine> _lines = [];

  /// Appends each line of [text] to the errors.
  void addError(String text) => _add(text, isError: true);

  /// Appends [line], the one closing a failed run, to the errors, marking
  /// the log [OutputLog.failed].
  void addFailure(String line) {
    _add(line, isError: true);
    _fails = true;
  }

  /// Appends [lines] as they are.
  void addLines(Iterable<OutputLine> lines) => _lines.addAll(lines);

  /// Appends each line of [text] to the output.
  void addOutput(String text) => _add(text, isError: false);

  /// Discards every line, and whether the run failed: those written
  /// before and those of the log.
  void clear() {
    _lines.clear();
    _fails = false;
    _clears = true;
  }

  /// Appends each line of [text].
  void _add(String text, {required bool isError}) {
    for (final line in text.split('\n')) {
      _lines.add((text: line, isError: isError));
    }
  }
}
