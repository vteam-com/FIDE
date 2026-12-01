import 'package:fide/widgets/side_by_side_diff.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SideBySideDiff.computeLines', () {
    test('a line edited in place shows as one modified row', () {
      const oldText = 'dependencies:\n  cloud_firestore: ^6.2.0\n\n  intl: any';
      const newText = 'dependencies:\n  cloud_firestore: ^7.1.0\n\n  intl: any';

      final lines = SideBySideDiff.computeLines(oldText, newText);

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
      final lines = SideBySideDiff.computeLines(
        'await loadFomBackend();',
        'await loadFromBackend();',
      );

      expect(lines.single.type, DiffType.modification);
      expect(lines.single.oldChanges, isEmpty);
      final added = lines.single.newChanges.single;
      expect(added.textInside(lines.single.newContent), 'r');
    });

    test('lines with little in common stay a deletion and an addition', () {
      final lines = SideBySideDiff.computeLines('alpha beta', 'xyz 123 q');

      expect(lines.map((l) => l.type).toList(), [
        DiffType.deletion,
        DiffType.addition,
      ]);
    });

    test('new file shows every line as an addition', () {
      final lines = SideBySideDiff.computeLines('', 'a\nb');

      expect(lines.every((l) => l.type == DiffType.addition), isTrue);
      expect(lines.map((l) => l.newLine).toList(), ['1', '2']);
    });
  });

  group('SideBySideDiff.changeStarts', () {
    test('marks the first line of each run of changes', () {
      const oldText = 'a\nb\nc\nd\ne';
      const newText = 'a\nB\nc\nd\nE\nF';

      final lines = SideBySideDiff.computeLines(oldText, newText);

      // Lines: a, -b, +B, c, d, -e, +E, +F.
      expect(SideBySideDiff.changeStarts(lines), [1, 5]);
    });

    test('no changes gives no starts', () {
      final lines = SideBySideDiff.computeLines('a\nb', 'a\nb');

      expect(SideBySideDiff.changeStarts(lines), isEmpty);
    });
  });
}
