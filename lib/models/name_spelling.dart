import 'dart:math' as math;

/// How close two names are written, telling a slip of the keyboard from
/// another name.
abstract final class NameSpelling {
  /// The shortest name a slip can be told of: `p`, a missing import's
  /// prefix, is one letter away from every one-letter variable.
  static const int _shortest = 4;

  /// The length from which a name may hold [_slipsInLong] slips.
  static const int _long = 8;

  /// How many slips a long name may hold, a short one holding one.
  static const int _slipsInLong = 2;

  /// How many letters a swap takes.
  static const int _swapped = 2;

  /// Whether [written] is [name] with a slip: the same letters in another
  /// case, or one letter missing, added, changed or swapped with the next,
  /// two in a long name.
  static bool isSlipOf(String written, String name) {
    final a = written.toLowerCase();
    final b = name.toLowerCase();
    if (a == b) return written != name;
    final shortest = math.min(a.length, b.length);
    if (shortest < _shortest) return false;
    return _slipsBetween(a, b) <= (shortest < _long ? 1 : _slipsInLong);
  }

  /// How many letters to add, remove, change or swap with the next to get
  /// [b] from [a], each letter once.
  static int _slipsBetween(String a, String b) {
    // How many it takes from the start of a to that of b, a row per
    // letter of a; the row before the last is read for two letters swapped
    var beforeLast = const <int>[];
    var last = List.generate(b.length + 1, (column) => column);
    for (var i = 1; i <= a.length; i++) {
      final row = [i];
      for (var j = 1; j <= b.length; j++) {
        final changed = a[i - 1] == b[j - 1] ? 0 : 1;
        final swapped =
            i > 1 &&
            j > 1 &&
            a.startsWith(b[j - 1], i - _swapped) &&
            b.startsWith(a[i - 1], j - _swapped);
        row.add(
          [
            last[j] + 1,
            row[j - 1] + 1,
            last[j - 1] + changed,
            if (swapped) beforeLast[j - _swapped] + 1,
          ].reduce(math.min),
        );
      }
      beforeLast = last;
      last = row;
    }
    return last.last;
  }
}
