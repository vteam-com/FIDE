import 'dart:math';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/output_entries.dart';
import 'package:fide/models/output_severity.dart';

part 'output_log.output_log_change.dart';

/// One line of an [OutputLog]: its [text] and whether it came as an error
/// (stderr).
typedef OutputLine = ({String text, bool isError});

/// Output and error lines captured from the commands a panel runs, in the
/// order they came, for its console: an immutable value, replaced by a new
/// one ([apply]) when lines come, so the views selecting it see the
/// change. It keeps the newest [AppMetric.outputLogMaxLines] lines, reads
/// each line's entry ([OutputEntries]) once, as it comes, and builds each
/// text once per log rather than on every read.
class OutputLog {
  /// Creates a log of [lines], the newest kept, whose [_entries] are
  /// read, after [dropped] lines dropped from its head; [failed] when
  /// they are those of a failed run.
  OutputLog._(
    List<OutputLine> lines,
    this._entries, {
    this.dropped = 0,
    this.failed = false,
  }) : _lines = List.unmodifiable(lines);

  /// A log holding [lines], the newest [AppMetric.outputLogMaxLines] kept.
  factory OutputLog.of(Iterable<OutputLine> lines) =>
      empty.apply(OutputLogChange()..addLines(lines));

  /// The log with no line.
  static final OutputLog empty = OutputLog._(const [], OutputEntries.empty);

  /// The kept lines, in the order they came.
  final List<OutputLine> _lines;

  /// The entries of [_lines], each line read once, as it came.
  final OutputEntries _entries;

  /// Lines dropped from the head to stay within the cap.
  final int dropped;

  /// Whether the lines kept are those of a failed run, ended by
  /// [OutputLogChange.addFailure]: its console opens on its errors.
  final bool failed;

  /// The error lines kept, each followed by a newline, in the order they
  /// came: those that came on stderr and those of an entry [OutputEntries]
  /// reads as an error, for a failed build's fix ([BuildFailure]).
  /// xcodebuild prints its errors on stdout, `No Accounts` and the
  /// provisioning profile's among them, its stderr holding only a warning
  /// and `** BUILD FAILED **`.
  late final String errors = _buildErrors();

  /// The entries kept that [OutputEntries] reads as errors, each with the
  /// lines continuing it (a failed test's stack trace, a framed exception
  /// report), each line followed by a newline: what the console's Errors
  /// filter shows, for the AI. Flutter prints a failed test and an
  /// exception caught while the app runs on stdout, which [errors] misses.
  late final String errorEntries = _buildErrorEntries();

  /// The output lines kept, each followed by a newline.
  late final String output = _buildOutput();

  /// Every line kept, in the order it came, each followed by a newline,
  /// headed by how many earlier lines were dropped.
  late final String text = _buildText();

  /// The lines of [text], without the newline ending each: every line
  /// kept, headed by how many earlier lines were dropped.
  late final List<String> lines = List.unmodifiable([
    if (dropped > 0) _droppedNote,
    for (final line in _lines) line.text,
  ]);

  /// The entries of [lines], the note of the lines dropped an entry of its
  /// own.
  late final OutputEntries entries = dropped > 0
      ? _entries.afterLine()
      : _entries;

  /// The indexes, among the lines of [text], of the error lines.
  late final Set<int> errorLines = Set.unmodifiable({
    for (final (index, line) in _lines.indexed)
      if (line.isError) index + (dropped > 0 ? 1 : 0),
  });

  /// Whether any entry kept is an error ([errorEntries] isn't empty).
  bool get hasErrorEntries => _entries.countOf(OutputSeverity.error) > 0;

  /// Whether no line is kept.
  bool get isEmpty => _lines.isEmpty;

  /// The note heading [text] once lines were dropped.
  String get _droppedNote => RunStrings.droppedEarlierLinesDropped(dropped);

  /// This log with [change] applied: emptied first when it clears it,
  /// then its lines appended, the oldest dropped beyond the cap; only the
  /// lines appended are read for their entries.
  OutputLog apply(OutputLogChange change) {
    final base = change._clears ? empty : this;
    final added = change._lines;
    final lines = [...base._lines, ...added];
    final overflow = max(0, lines.length - AppMetric.outputLogMaxLines);
    final entries = base._entries.appended(
      [for (final line in added) line.text],
      errorLines: {
        for (final (index, line) in added.indexed)
          if (line.isError) index,
      },
    );
    return OutputLog._(
      lines.sublist(overflow),
      entries.withoutFirst(overflow),
      dropped: base.dropped + overflow,
      failed: base.failed || change._fails,
    );
  }

  /// Builds [errorEntries] from the lines.
  String _buildErrorEntries() {
    final buffer = StringBuffer();
    for (final (:start, :end) in _entries.rangesOf(OutputSeverity.error)) {
      for (final line in _lines.sublist(start, end)) {
        buffer.writeln(line.text);
      }
    }
    return buffer.toString();
  }

  /// Builds [errors] from the lines.
  String _buildErrors() {
    final inErrorEntries = {
      for (final (:start, :end) in _entries.rangesOf(OutputSeverity.error))
        for (var index = start; index < end; index++) index,
    };
    final buffer = StringBuffer();
    for (final (index, line) in _lines.indexed) {
      if (line.isError || inErrorEntries.contains(index)) {
        buffer.writeln(line.text);
      }
    }
    return buffer.toString();
  }

  /// Builds [text] from the lines.
  String _buildText() {
    if (_lines.isEmpty) return '';
    final buffer = StringBuffer();
    if (dropped > 0) buffer.writeln(_droppedNote);
    for (final line in _lines) {
      buffer.writeln(line.text);
    }
    return buffer.toString();
  }

  /// Builds [output] from the lines that came as output.
  String _buildOutput() {
    final buffer = StringBuffer();
    for (final line in _lines) {
      if (!line.isError) buffer.writeln(line.text);
    }
    return buffer.toString();
  }
}
