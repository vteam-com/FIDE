import 'package:fide/models/status_tone.dart';

/// The severities the Language Server Protocol gives a diagnostic, in the
/// order it numbers them from 1, with the tone FIDE shows each in.
enum LspSeverity {
  /// An error, which a diagnostic giving no severity has.
  error(StatusTone.error),

  /// A warning.
  warning(StatusTone.warning),

  /// An information.
  info(StatusTone.info),

  /// A hint, which `dart analyze` never prints.
  hint(StatusTone.neutral);

  const LspSeverity(this.tone);

  /// The tone FIDE shows a diagnostic of this severity in.
  final StatusTone tone;

  /// The number the protocol sends for this severity.
  int get code => index + 1;

  /// The severity the protocol numbers [code]; null for a number it
  /// doesn't define.
  static LspSeverity? of(int code) =>
      code >= 1 && code <= values.length ? values[code - 1] : null;

  /// The severity marking [tone]: a hint for a tone that is no problem.
  static LspSeverity ofTone(StatusTone tone) => switch (tone) {
    StatusTone.error => error,
    StatusTone.warning => warning,
    StatusTone.info => info,
    StatusTone.success || StatusTone.neutral => hint,
  };
}
