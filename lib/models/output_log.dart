import 'dart:collection';

import 'package:fide/constants/core_constants.dart';

/// Output and error lines captured from the commands a panel runs, in the
/// order they came, for its console. It keeps the newest
/// [AppMetric.outputLogMaxLines] lines, and builds each text once per
/// change rather than on every read.
class OutputLog {
  /// The kept lines, each with whether it came as an error (stderr).
  final Queue<({String text, bool isError})> _lines = Queue();

  /// Lines dropped from the head to stay within the cap.
  int _dropped = 0;

  bool _failed = false;

  /// [text], or null when the lines changed since it was built.
  String? _text;

  /// [errorLines], or null when the lines changed since they were found.
  Set<int>? _errorLines;

  /// [errors], or null when the lines changed since it was built.
  String? _errors;

  /// [output], or null when the lines changed since it was built.
  String? _output;

  /// The error lines kept, each followed by a newline, for the AI's Fix
  /// Build.
  String get errors => _errors ??= _join(isError: true);

  /// Whether the lines kept are those of a failed run, ended by
  /// [addFailure]: its console opens on its errors.
  bool get failed => _failed;

  /// Whether any error line is kept.
  bool get hasErrors => _lines.any((line) => line.isError);

  /// Whether no line is kept.
  bool get isEmpty => _lines.isEmpty;

  /// The output lines kept, each followed by a newline.
  String get output => _output ??= _join(isError: false);

  /// Every line kept, in the order it came, each followed by a newline,
  /// headed by how many earlier lines were dropped.
  String get text => _text ??= _buildText();

  /// The indexes, among the lines of [text], of the error lines.
  Set<int> get errorLines => _errorLines ??= {
    for (final (index, line) in _lines.indexed)
      if (line.isError) index + (_dropped > 0 ? 1 : 0),
  };

  /// Appends each line of [text] to the errors.
  void addError(String text) => _add(text, isError: true);

  /// Appends [line], the one closing a failed run, to the errors, marking
  /// the log [failed].
  void addFailure(String line) {
    _add(line, isError: true);
    _failed = true;
  }

  /// Appends each line of [text] to the output.
  void addOutput(String text) => _add(text, isError: false);

  /// Discards every line, and whether the run failed.
  void clear() {
    _lines.clear();
    _dropped = 0;
    _failed = false;
    _changed();
  }

  /// Appends each line of [text], dropping the oldest beyond the cap.
  void _add(String text, {required bool isError}) {
    for (final line in text.split('\n')) {
      _lines.add((text: line, isError: isError));
    }
    while (_lines.length > AppMetric.outputLogMaxLines) {
      _lines.removeFirst();
      _dropped++;
    }
    _changed();
  }

  /// Builds [text] from the lines.
  String _buildText() {
    if (_lines.isEmpty) return '';
    final buffer = StringBuffer();
    if (_dropped > 0) buffer.writeln('… $_dropped earlier lines dropped');
    for (final line in _lines) {
      buffer.writeln(line.text);
    }
    return buffer.toString();
  }

  /// Forgets the texts built from the lines.
  void _changed() {
    _text = null;
    _errorLines = null;
    _errors = null;
    _output = null;
  }

  /// The lines that came as errors, or as output, each followed by a
  /// newline.
  String _join({required bool isError}) {
    final buffer = StringBuffer();
    for (final line in _lines) {
      if (line.isError == isError) buffer.writeln(line.text);
    }
    return buffer.toString();
  }
}
