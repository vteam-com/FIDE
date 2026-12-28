import 'package:fide/models/merge_conflict.dart';
import 'package:fide/models/text_edit.dart';
import 'package:flutter_test/flutter_test.dart';

/// A conflict between the lines [ours] and [theirs], each with its line
/// break, with the common [base] when given.
String conflictOf(String ours, String theirs, {String? base}) => [
  '<<<<<<< HEAD\n$ours',
  if (base != null) '||||||| 1a2b3c4\n$base',
  '=======\n$theirs>>>>>>> feature\n',
].join();

void main() {
  test('reads each conflict, its sides, their names and its line', () {
    final text = 'a\n${conflictOf('b\n', 'c\n')}d\n${conflictOf('', 'e\n')}';

    final [first, second] = MergeConflict.allIn(text);

    expect(
      (first.ours, first.theirs, first.oursLabel, first.theirsLabel),
      ('b\n', 'c\n', 'HEAD', 'feature'),
    );
    expect((first.line, second.line), (2, 8));
    expect((second.ours, second.theirs), ('', 'e\n'));
  });

  test('each choice keeps its lines, the common ones dropped', () {
    final text = 'a\n${conflictOf('b\n', 'c\n', base: 'x\n')}d\n';
    final conflict = MergeConflict.allIn(text).single;

    String resolved(ConflictChoice choice) =>
        TextEdit.applyAll(text, [conflict.resolvedWith(choice)]);

    expect(resolved(ConflictChoice.ours), 'a\nb\nd\n');
    expect(resolved(ConflictChoice.theirs), 'a\nc\nd\n');
    expect(resolved(ConflictChoice.both), 'a\nb\nc\nd\n');
  });

  test('a conflict missing a mark, or marks elsewhere, is none', () {
    expect(MergeConflict.allIn('<<<<<<< HEAD\na\n>>>>>>> b\n'), isEmpty);
    expect(MergeConflict.allIn('Title\n=======\ntext\n'), isEmpty);
    expect(MergeConflict.allIn("const a = '<<<<<<< HEAD';\n"), isEmpty);
  });

  group('imports', () {
    /// The lines merging the imports of [ours] and [theirs] writes; null
    /// when they are not merged.
    String? merged(String ours, String theirs) =>
        MergeConflict.allIn(conflictOf(ours, theirs))
            .single
            .importsMerged
            ?.replacement;

    test('of both sides are kept once, in order, exports last', () {
      expect(
        merged(
          "import 'package:a/c.dart';\nimport 'package:a/a.dart';\n",
          "import 'dart:io';\nimport 'package:a/a.dart';\n"
              "export 'package:a/b.dart';\n",
        ),
        "import 'dart:io';\n"
        "import 'package:a/a.dart';\n"
        "import 'package:a/c.dart';\n"
        "export 'package:a/b.dart';\n",
      );
    });

    test('are not merged beside code or a comment, nor when they differ', () {
      const import = "import 'a.dart';\n";
      expect(merged(import, '${import}class A {}\n'), isNull);
      expect(merged(import, '// why\n$import'), isNull);
      expect(merged(import, "import 'a.dart' as a;\n"), isNull);
      expect(merged(import, "part 'a.g.dart';\n"), isNull);
      expect(merged('', ''), isNull);
    });
  });
}
