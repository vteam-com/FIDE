import 'package:fide/models/status_tone.dart';

/// Whether a row of a side-by-side diff is unchanged, added, deleted or
/// modified.
enum DiffType {
  /// The line is the same in both versions.
  equal,

  /// The line is only in the modified version.
  addition,

  /// The line is only in the original version.
  deletion,

  /// The line is in both versions, a few of its characters changed.
  modification;

  /// The tone coloring the line, as Git's `+`/`-` badges do: success when
  /// added, error when deleted, null when unchanged.
  StatusTone? get tone => switch (this) {
    DiffType.equal => null,
    DiffType.addition => StatusTone.success,
    DiffType.deletion => StatusTone.error,
    DiffType.modification => StatusTone.warning,
  };
}
