import 'package:fide/models/status_tone.dart';

/// How much an entry of command output matters, from its first line.
enum OutputSeverity {
  /// A step or result: what a console shows by default.
  info(null),

  /// Something to look at that didn't stop the command.
  warning(StatusTone.warning),

  /// Something that failed.
  error(StatusTone.error);

  const OutputSeverity(this.tone);

  /// The tone giving entries of this severity their icon and color; null
  /// for plain output, drawn in the console's text color.
  final StatusTone? tone;
}
