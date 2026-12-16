part of 'output_panel.dart';

/// The key of a block's paragraph: its lines, and how many blocks before
/// it have the same.
typedef _BlockKey = ValueKey<(_LineBlock, int)>;

/// Lines [start] to [end] of a console's [lines], each with its entry's
/// severity among [severities]: equal to another block of the same lines
/// of the same severities wherever it is, compared line by line, so a
/// block is told without joining its lines into one text.
@immutable
class _LineBlock {
  /// Creates the block of [lines] from [start] to [end].
  const _LineBlock(this.lines, this.severities, this.start, this.end);

  /// Every line of the console, the block's among them.
  final List<String> lines;

  /// The severity of each of [lines].
  final List<OutputSeverity> severities;

  /// The index of the block's first line.
  final int start;

  /// The index of the line after the block's last.
  final int end;

  /// How many lines the block holds.
  int get length => end - start;

  @override
  int get hashCode => Object.hash(
    length,
    lines[start],
    lines[end - 1],
    severities[start],
    severities[end - 1],
  );

  @override
  bool operator ==(Object other) {
    if (other is! _LineBlock || other.length != length) return false;
    for (var offset = 0; offset < length; offset++) {
      if (lines[start + offset] != other.lines[other.start + offset] ||
          severities[start + offset] !=
              other.severities[other.start + offset]) {
        return false;
      }
    }
    return true;
  }
}
