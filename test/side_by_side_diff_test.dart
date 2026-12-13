import 'package:fide/models/diff_type.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/line_diff.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LineDiff.computeLines', () {
    test('a line edited in place shows as one modified row', () {
      const oldText = 'dependencies:\n  cloud_firestore: ^6.2.0\n\n  intl: any';
      const newText = 'dependencies:\n  cloud_firestore: ^7.1.0\n\n  intl: any';

      final lines = LineDiff.computeLines(oldText, newText);

      expect(lines.map((l) => l.type).toList(), [
        DiffType.equal,
        DiffType.modification,
        DiffType.equal,
        DiffType.equal,
      ]);
      expect(lines[1].oldContent, '  cloud_firestore: ^6.2.0');
      expect(lines[1].newContent, '  cloud_firestore: ^7.1.0');
      expect(lines[2].oldLine, '3');
      expect(lines[2].newLine, '3');
      expect(lines[3].newContent, '  intl: any');
    });

    test('marks only the characters changed in a modified line', () {
      final lines = LineDiff.computeLines(
        'await loadFomBackend();',
        'await loadFromBackend();',
      );

      expect(lines.single.type, DiffType.modification);
      expect(lines.single.oldChanges, isEmpty);
      final added = lines.single.newChanges.single;
      expect(added.textInside(lines.single.newContent), 'r');
    });

    test('lines with little in common stay a deletion and an addition', () {
      final lines = LineDiff.computeLines('alpha beta', 'xyz 123 q');

      expect(lines.map((l) => l.type).toList(), [
        DiffType.deletion,
        DiffType.addition,
      ]);
    });

    test('new file shows every line as an addition', () {
      final lines = LineDiff.computeLines('', 'a\nb');

      expect(lines.every((l) => l.type == DiffType.addition), isTrue);
      expect(lines.map((l) => l.newLine).toList(), ['1', '2']);
    });
  });

  group('LineDiff.changeStarts', () {
    test('marks the first line of each run of changes', () {
      const oldText = 'a\nb\nc\nd\ne';
      const newText = 'a\nB\nc\nd\nE\nF';

      final lines = LineDiff.computeLines(oldText, newText);

      // Lines: a, -b, +B, c, d, -e, +E, +F.
      expect(LineDiff.changeStarts(lines), [1, 5]);
    });

    test('no changes gives no starts', () {
      final lines = LineDiff.computeLines('a\nb', 'a\nb');

      expect(LineDiff.changeStarts(lines), isEmpty);
    });
  });

  group('LineDiff.discardChange', () {
    /// [newText] with its change number [change] discarded.
    String discard(String oldText, String newText, int change) {
      final rows = LineDiff.computeLines(oldText, newText);
      final start = LineDiff.changeStarts(rows)[change];
      return TextEdit.applyAll(newText, [LineDiff.discardChange(rows, start)]);
    }

    test('puts a modified line back, leaving the other changes', () {
      expect(discard('a\nb\nc\nd', 'a\nB!\nc\nD', 0), 'a\nb\nc\nD');
      expect(discard('a\nb\nc\nd', 'a\nB!\nc\nD', 1), 'a\nB!\nc\nd');
    });

    test('removes added lines, wherever they are', () {
      expect(discard('a\nb', 'x\na\nb', 0), 'a\nb');
      expect(discard('a\nb', 'a\nx\ny\nb', 0), 'a\nb');
      expect(discard('a\nb', 'a\nb\nx', 0), 'a\nb');
      expect(discard('', 'a\nb', 0), '');
    });

    test('writes deleted lines back, wherever they were', () {
      expect(discard('x\na\nb', 'a\nb', 0), 'x\na\nb');
      expect(discard('a\nx\ny\nb', 'a\nb', 0), 'a\nx\ny\nb');
      expect(discard('a\nb\nx', 'a\nb', 0), 'a\nb\nx');
    });

    test('discarding every change gives the original back', () {
      const pairs = [
        ('a\nb\nc\nd\ne', 'a\nB\nc\nd\nE\nF'),
        ('one\ntwo\nthree\n', 'zero\none\n2\nthree\nfour\n'),
        ('keep\ngone\nkeep too', 'keep\nkeep too\nnew'),
        ('', 'only new'),
        ('only old', ''),
      ];
      for (final (oldText, newText) in pairs) {
        final rows = LineDiff.computeLines(oldText, newText);
        final edits = [
          for (final start in LineDiff.changeStarts(rows))
            LineDiff.discardChange(rows, start),
        ];
        expect(TextEdit.applyAll(newText, edits), oldText);
      }
    });
  });
}
