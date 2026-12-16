import 'dart:io';

import 'package:fide/models/source_location.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/spelling_analyzer.dart';
import 'package:fide/services/spelling_ignorer.dart';
import 'package:fide/services/spelling_ignores.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A test file holding a dummy key written over several lines.
const String _keyFile = '''
void main() {}

/// The public half of the key.
const String _publicKeyPem = \'\'\'
-----BEGIN PUBLIC KEY-----
kjbqzwx
uopaqzx
-----END PUBLIC KEY-----
\'\'\';
''';

/// A test file holding dummy data written over several lines, no key.
const String _dataFile = '''
void main() {}

/// Rows of a statement to import.
const String _rows = \'\'\'
kjbqzwx;12
uopaqzx;34
\'\'\';
''';

void main() {
  const path = '/project/test/key_test.dart';
  const comment = SpellingIgnores.comment;

  test('a comment ending a line skips that line', () {
    expect(
      SpellingIgnores.skippedLines(path, 'var a = 1;\nvar b = 2; $comment\n'),
      {2},
    );
  });

  test('a comment alone on its line skips the line after it', () {
    expect(
      SpellingIgnores.skippedLines(path, 'var a = 1;\n$comment\nvar b = 2;\n'),
      containsAll([3]),
    );
  });

  test('a string starting on a skipped line is skipped to its end', () {
    final ignored = SpellingIgnores.ignoringAll(path, _keyFile, [6]);
    final skipped = SpellingIgnores.skippedLines(path, ignored)!;
    // The key now spans lines 5 to 10, under the comment on line 4
    expect(skipped, containsAll([5, 6, 7, 8, 9, 10]));
    expect(skipped, isNot(contains(2)));
  });

  test('a comment among those a file starts with skips the whole file', () {
    expect(
      SpellingIgnores.skippedLines(path, '$comment\n\nvar a = 1;\n'),
      isNull,
    );
  });

  test('ignoring a place in a string over several lines writes the comment '
      'above the line starting it, under its doc comment', () {
    final ignored = SpellingIgnores.ignoringAll(path, _keyFile, [6, 7]);
    expect(
      ignored,
      _keyFile.replaceFirst(
        "const String _publicKeyPem = '''",
        "$comment\nconst String _publicKeyPem = '''",
      ),
    );
    // Once is enough
    expect(SpellingIgnores.ignoringAll(path, ignored, [6]), ignored);
  });

  test('ignoring places of code and of a string at once writes the '
      'comment above each', () {
    const code = "void f() {\n  print('kjbqzwx');\n}\n";
    const keyStart = "const String _publicKeyPem = '''";
    // The key's lines, 9 and 10, follow the code's 3
    expect(
      SpellingIgnores.ignoringAll(path, '$code$_keyFile', [2, 9, 10]),
      "void f() {\n  $comment\n  print('kjbqzwx');\n}\n"
      '${_keyFile.replaceFirst(keyStart, '$comment\n$keyStart')}',
    );
  });

  test('ignoring a place of code writes the comment above it, indented as '
      'it', () {
    const code = 'void f() {\n  print(\'kjbqzwx\');\n}\n';
    expect(
      SpellingIgnores.ignoringAll(path, code, [2]),
      "void f() {\n  $comment\n  print('kjbqzwx');\n}\n",
    );
  });

  group('ignoring a whole file', () {
    test('writes the comment atop it, so the check skips it', () {
      const code = "void f() {\n  print('kjbqzwx');\n}\n";
      final ignored = SpellingIgnores.ignoringFile(path, code);
      expect(ignored, '$comment\n$code');
      expect(SpellingIgnores.skippedLines(path, ignored), isNull);
      // Once is enough
      expect(SpellingIgnores.ignoringFile(path, ignored), ignored);
    });

    test('drops the comments skipping a line, alone or ending one', () {
      const code =
          'void f() {\n'
          '  $comment\n'
          "  print('kjbqzwx');\n"
          "  print('uopaqzx'); $comment\n"
          '}\n';
      expect(
        SpellingIgnores.ignoringFile(path, code),
        '$comment\n'
        'void f() {\n'
        "  print('kjbqzwx');\n"
        "  print('uopaqzx');\n"
        '}\n',
      );
    });

    test('keeps the other codes a comment names, and strings as written', () {
      const code =
          'void f() {\n'
          '  print(1); // ignore: fcheck_spelling, fcheck_magic_numbers\n'
          "  print('$comment');\n"
          '}\n';
      expect(
        SpellingIgnores.ignoringFile(path, code),
        '$comment\n'
        'void f() {\n'
        '  print(1); // ignore: fcheck_magic_numbers\n'
        "  print('$comment');\n"
        '}\n',
      );
    });

    test('keeps a script\'s interpreter line first', () {
      const code = '#!/usr/bin/env dart\nvoid main() {}\n';
      expect(
        SpellingIgnores.ignoringFile(path, code),
        '#!/usr/bin/env dart\n$comment\nvoid main() {}\n',
      );
    });
  });

  group('in a project', () {
    late Directory project;

    setUp(() => project = Directory.systemTemp.createTempSync('ignores'));
    tearDown(() => project.deleteSync(recursive: true));

    test('Ignore in Code leaves the places out of the check', () async {
      final file = File(p.join(project.path, 'test', 'key_test.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(_dataFile);
      final before = const SpellingAnalyzer().analyze(project.path);
      expect(before.misspelled, containsAll(['kjbqzwx', 'uopaqzx']));

      final planned = await const SpellingIgnorer(reader: FileContentReader())
          .plan([for (final f in before.findings) f.location]);
      file.writeAsStringSync(planned[file.path]!);

      final after = const SpellingAnalyzer().analyze(project.path);
      expect(after.findings, isEmpty);
    });

    test('skips the places of an ARB file, which holds no comment', () async {
      final planned = await const SpellingIgnorer(reader: FileContentReader())
          .plan([SourceLocation(p.join(project.path, 'lib', 'app_en.arb'), 2)]);
      expect(planned, isEmpty);
    });
  });
}
