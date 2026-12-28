import 'package:fide/services/line_diff.dart';
import 'package:fide/services/staged_changes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const committed = 'a\nb\nc\nd\ne\n';
  // b modified, d deleted, f added at the end
  const modified = 'a\nB\nc\ne\nf\n';
  final rows = LineDiff.computeLines(committed, modified);
  final [first, second, third] = LineDiff.changeStarts(rows);

  /// The staged changes of [text], the file's staged text.
  StagedChanges stagedAs(String text) =>
      StagedChanges(committed: committed, staged: text, modified: modified);

  test('nothing is staged while the staged text is the committed one', () {
    final staged = stagedAs(committed);

    expect([
      for (final change in [first, second, third])
        staged.isStaged(rows, change),
    ], everyElement(isFalse));
  });

  test('staging a change stages it alone', () {
    final staged = stagedAs(committed);

    expect(staged.staging(rows, first), 'a\nB\nc\nd\ne\n');
    expect(staged.staging(rows, second), 'a\nb\nc\ne\n');
    expect(staged.staging(rows, third), 'a\nb\nc\nd\ne\nf\n');
  });

  test('staging each change in turn stages the whole text, unstaging each '
      'the committed one', () {
    var text = committed;
    for (final change in [third, first, second]) {
      text = stagedAs(text).staging(rows, change);
      expect(stagedAs(text).isStaged(rows, change), isTrue);
    }
    expect(text, modified);

    for (final change in [second, third, first]) {
      text = stagedAs(text).unstaging(rows, change);
      expect(stagedAs(text).isStaged(rows, change), isFalse);
    }
    expect(text, committed);
  });

  test('a change edited since it was staged is no longer staged, staging it '
      'again takes the edit', () {
    final staged = stagedAs('a\nBB\nc\nd\ne\n');

    expect(staged.isStaged(rows, first), isFalse);
    expect(staged.staging(rows, first), 'a\nB\nc\nd\ne\n');
  });

  test('long texts are compared in the background alike', () async {
    final tail = 'x\n' * LineDiff.maxInlineDiffLength;
    final longRows = LineDiff.computeLines('a\n$tail', 'b\n$tail');

    final staged = await StagedChanges.compare(
      committed: 'a\n$tail',
      staged: 'a\n$tail',
      modified: 'b\n$tail',
    );

    expect(staged.staging(longRows, 0), 'b\n$tail');
  });
}
