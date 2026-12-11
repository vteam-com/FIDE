part of 'unified_diff.dart';

/// One line of a file's diff: added, removed, unchanged, or a header.
class DiffLine {
  /// Reads [line], in the run of changed lines [block], added [isAnew]
  /// when no line removed comes right before it.
  DiffLine(String line, {required this.block, required this.isAnew})
    : isAdded = line.startsWith(addedSign),
      isRemoved = line.startsWith(_removedSign),
      text = _signs.any(line.startsWith) ? line.substring(1) : line;

  /// What starts a line added, in a unified diff and beside the line in
  /// a side-by-side one.
  static const String addedSign = '+';

  /// What starts a line removed.
  static const String _removedSign = '-';

  /// What starts a line unchanged.
  static const String _unchangedSign = ' ';

  /// What starts a line added, removed or unchanged.
  static const List<String> _signs = [addedSign, _removedSign, _unchangedSign];

  /// A letter, which a line carrying meaning has, unlike `}` or `);`.
  static final RegExp _letter = RegExp('[A-Za-z]');

  /// The run of changed lines the line is part of.
  final int block;

  /// Whether the line is added.
  final bool isAdded;

  /// Whether the line is added, replacing no line removed.
  final bool isAnew;

  /// Whether the line is removed.
  final bool isRemoved;

  /// Whether another section tells the line, moved or renamed, or it is
  /// only indented anew, so the changes section leaves it out.
  bool isTold = false;

  /// The file a line added moved from, when it moved unchanged.
  FileDiff? movedFrom;

  /// The type the line is in, on its side of the change; null at the top
  /// level.
  String? scope;

  /// The line removed a line added moved from, when it moved unchanged.
  DiffLine? twin;

  /// The line without its sign.
  final String text;

  /// The line without its sign nor the spaces around it.
  late final String code = text.trim();

  /// Whether the line carries meaning: it has a letter.
  bool get hasLetter => _letter.hasMatch(code);

  /// The line with its sign.
  String get signed => isAdded
      ? '$addedSign$text'
      : isRemoved
      ? '$_removedSign$text'
      : text;
}
