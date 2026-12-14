import 'package:fide/services/reflow_safe_terminal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

void main() {
  /// The lines the terminals keep, few so the scrollback fills up.
  const int maxLines = 20;

  /// Lines printed, more than [maxLines], so the oldest scroll away.
  const int printedLines = 30;

  /// The width lines are printed at, then reflowed to and back.
  const int narrowWidth = 40;
  const int wideWidth = 80;
  const int screenHeight = 5;

  /// How far each line runs past [narrowWidth], so it wraps there.
  const int overflow = 20;

  /// A line wrapping at [narrowWidth], merging back at [wideWidth].
  String lineOf(int index) => '${'x' * (narrowWidth + overflow)} $index';

  /// [terminal], sized [narrowWidth] wide, after [printedLines] lines,
  /// widened, then narrowed again.
  void printAndReflow(Terminal terminal) {
    terminal.resize(narrowWidth, screenHeight);
    for (var i = 0; i < printedLines; i++) {
      terminal.write('${lineOf(i)}\r\n');
    }
    terminal
      ..resize(wideWidth, screenHeight)
      ..resize(narrowWidth, screenHeight)
      ..resize(wideWidth, screenHeight);
  }

  test('xterm alone fails to reflow a scrollback that filled up', () {
    // Shows the bug ReflowSafeTerminal works around: when xterm fixes it,
    // this fails, and ReflowSafeTerminal can go
    expect(
      () => printAndReflow(Terminal(maxLines: maxLines)),
      throwsA(isA<TypeError>()),
    );
  });

  test('reflows a scrollback that filled up, its last lines kept', () {
    final terminal = ReflowSafeTerminal(maxLines: maxLines);

    printAndReflow(terminal);

    final buffer = terminal.buffer;
    final text = [
      for (var i = 0; i < buffer.height; i++)
        buffer.lines[i].toString().trimRight(),
    ];
    expect(text, contains(lineOf(printedLines - 1)));
    expect(
      text.where((line) => line.startsWith('x')),
      everyElement(matches(RegExp(r'^x+ \d+$'))),
    );
  });
}
