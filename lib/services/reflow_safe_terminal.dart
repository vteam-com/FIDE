import 'package:xterm/xterm.dart';

/// A [Terminal] whose resizes survive a scrollback that has filled up.
///
/// xterm 4.0.0's reflow writes the rewrapped lines into the buffer's ring
/// from where it currently starts, then reads them back from slot 0
/// (`IndexAwareCircularBuffer.replaceWith`). Once more lines than
/// `maxLines` were printed, the ring no longer starts at slot 0, so a
/// reflow ending with fewer lines leaves empty slots inside the buffer,
/// and the next resize fails on them with a null check. Realigning the
/// ring to slot 0 before each resize keeps reflow working.
class ReflowSafeTerminal extends Terminal {
  /// A terminal keeping at most [maxLines] lines, the screen's included.
  ReflowSafeTerminal({required super.maxLines});

  @override
  void resize(
    int newWidth,
    int newHeight, [
    int? pixelWidth,
    int? pixelHeight,
  ]) {
    // Only the main buffer reflows: the alternate one is resized as is
    final lines = mainBuffer.lines;
    final capacity = lines.maxLength;
    // Setting a new capacity copies the lines into a ring starting at
    // slot 0; setting it back keeps them there
    lines
      ..maxLength = capacity + 1
      ..maxLength = capacity;
    super.resize(newWidth, newHeight, pixelWidth, pixelHeight);
  }
}
