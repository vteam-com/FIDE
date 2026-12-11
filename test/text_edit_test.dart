import 'package:fide/models/text_edit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// [text] with [edits] applied one by one from the last.
  String applyOneByOne(String text, List<TextEdit> edits) {
    var result = text;
    for (final edit in [...edits]..sort((a, b) => b.offset - a.offset)) {
      result = result.replaceRange(edit.offset, edit.end, edit.replacement);
    }
    return result;
  }

  test('applyAll makes edits given in any order at their offsets', () {
    expect(
      TextEdit.applyAll('const a = 1;', const [
        TextEdit.insert(12, '!'),
        TextEdit.remove(0, 6),
        TextEdit(6, 1, 'b'),
      ]),
      'b = 1;!',
    );
  });

  test('applyAll gives the same text as edits one by one', () {
    const source = 'class A {\n  final int a = 1;\n}\n';
    final samples = <List<TextEdit>>[
      [],
      [const TextEdit.insert(0, '// x\n')],
      [const TextEdit.insert(source.length, '// end\n')],
      [
        const TextEdit(0, 5, 'mixin'),
        const TextEdit(18, 1, 'b'),
        const TextEdit(26, 1, '2'),
      ],
      // Adjacent edits and an empty replacement
      [
        const TextEdit(6, 1, 'B'),
        const TextEdit.remove(7, 9),
        const TextEdit.insert(9, '{ '),
      ],
      [const TextEdit.range(0, source.length, 'all')],
    ];
    for (final edits in samples) {
      expect(
        TextEdit.applyAll(source, edits),
        applyOneByOne(source, edits),
        reason: '$edits',
      );
    }
  });

  test('applyAll makes an edit given twice once', () {
    expect(
      TextEdit.applyAll('abc', const [
        TextEdit.insert(1, 'x'),
        TextEdit.insert(1, 'x'),
      ]),
      'axbc',
    );
  });

  test('applyAll refuses edits that overlap', () {
    expect(
      () => TextEdit.applyAll('abcdefg', const [
        TextEdit(0, 4, 'x'),
        TextEdit(2, 3, 'yz'),
      ]),
      throwsA(isA<OverlappingEditsException>()),
    );
    expect(
      () => TextEdit.applyAll('abc', const [
        TextEdit.insert(1, 'x'),
        TextEdit.insert(1, 'y'),
      ]),
      throwsA(isA<OverlappingEditsException>()),
    );
  });

  test('applyAll throws on an edit outside the text', () {
    expect(
      () => TextEdit.applyAll('abc', const [TextEdit.remove(2, 7)]),
      throwsRangeError,
    );
    expect(
      () => TextEdit.applyAll('abc', const [TextEdit(-1, 1, '')]),
      throwsRangeError,
    );
  });

  test('wholeLines spans the lines of a range through the line break', () {
    const content = 'a\n  bc\nd';

    expect(TextEdit.wholeLines(content, 4, 5), const TextEdit.remove(2, 7));
    expect(
      TextEdit.wholeLines(content, 7, 8, 'x\n'),
      const TextEdit.range(7, 8, 'x\n'),
    );
  });

  test('tidiedIn cuts one of the blank lines around the lines cut', () {
    const content = 'a\n\nb\n\nc\n';
    final cut = TextEdit.wholeLines(content, 3, 3);

    expect(TextEdit.applyAll(content, [cut.tidiedIn(content)]), 'a\n\nc\n');
    const tight = 'a\nb\nc\n';
    final kept = TextEdit.wholeLines(tight, 2, 2);
    expect(kept.tidiedIn(tight), kept);
  });
}
