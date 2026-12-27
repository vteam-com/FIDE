import 'package:fide/models/text_edit.dart';

/// One small change to code that a test of it should notice: a flag
/// turned, or a comparison reversed.
class CodeMutation {
  /// Creates the change [edit] makes at [line], turning [before] into
  /// [after].
  const CodeMutation({
    required this.edit,
    required this.line,
    required this.before,
    required this.after,
  });

  /// The code around the change once made.
  final String after;

  /// The code around the change as it is, enough to recognize it.
  final String before;

  /// The change, in the file's text.
  final TextEdit edit;

  /// The line it is on, 1-based.
  final int line;
}
