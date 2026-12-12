import 'package:fide/models/line_column.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const text = 'ab\ncde\n\nf';

  test('positionOf counts lines and columns from 1', () {
    expect(TextOffsets.positionOf(text, 0), const LineColumn(1, 1));
    expect(TextOffsets.positionOf(text, 4), const LineColumn(2, 2));
    expect(TextOffsets.positionOf(text, 7), const LineColumn(3, 1));
    expect(TextOffsets.positionOf(text, 99), const LineColumn(4, 2));
  });

  test('offsetOf inverts positionOf and clamps the column', () {
    expect(TextOffsets.offsetOf(text, 2, column: 2), 4);
    expect(TextOffsets.offsetOf(text, 2, column: 99), 6);
    expect(TextOffsets.offsetOf(text, 5), isNull);
    expect(TextOffsets.offsetOf(text, 0), isNull);
  });

  test('formattedOffset follows the code through a new layout', () {
    const code = 'f(a, Center(child: x,));';
    const formatted = 'f(\n  a,\n  Center(child: x),\n);\n';

    expect(
      TextOffsets.formattedOffset(code, formatted, code.indexOf('Center')),
      formatted.indexOf('Center'),
    );
    expect(TextOffsets.formattedOffset(code, formatted, 0), 0);
    expect(
      TextOffsets.formattedOffset(code, formatted, code.indexOf('x')),
      formatted.indexOf('x'),
    );
  });

  /// The position of [offset] in [text] by counting the newlines before
  /// it, as positionOf did before it stopped copying the text.
  LineColumn positionByCopy(String text, int offset) {
    final end = offset.clamp(0, text.length);
    final before = text.substring(0, end);
    return LineColumn(
      '\n'.allMatches(before).length + 1,
      end - before.lastIndexOf('\n'),
    );
  }

  test('positionOf gives the same positions at every offset', () {
    for (final sample in ['', 'a', '\n', '\n\n', text, 'x\r\ny\n', 'é😀\nz']) {
      for (var offset = -1; offset <= sample.length + 1; offset++) {
        expect(
          TextOffsets.positionOf(sample, offset),
          positionByCopy(sample, offset),
          reason: 'offset $offset of ${sample.codeUnits}',
        );
      }
    }
  });

  test('a line runs from its start through its line break', () {
    const text = 'ab\ncd\nef';

    expect(TextOffsets.lineStartOf(text, 4), 3);
    expect(TextOffsets.lineStartOf(text, 3), 3);
    expect(TextOffsets.lineStartOf(text, 0), 0);
    expect(TextOffsets.lineEndAfter(text, 4), 6);
    expect(TextOffsets.lineEndAfter(text, 7), text.length);
  });

  test('lineEndOf finds the line break; indentOf the line\'s indent', () {
    const text = 'a\n  \tbc d\ne';

    expect(TextOffsets.lineEndOf(text, 3), 9);
    expect(TextOffsets.lineEndOf(text, 10), text.length);
    expect(TextOffsets.indentOf(text, 5), '  \t');
    expect(TextOffsets.indentOf(text, 8), '  \t');
    expect(TextOffsets.indentOf(text, 0), '');
  });
}
