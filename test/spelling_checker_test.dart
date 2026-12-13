import 'package:fide/services/spelling_checker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a known word with a regular ending is accepted', () {
    final checker = SpellingChecker({'widget', 'box', 'copy', 'study'});
    final result = checker.check(
      'a.dart',
      'widgets boxes copied studying copies',
    );

    expect(result.findings, isEmpty);
  });

  test('the words named by the user are known without an allowlist', () {
    final checker = SpellingChecker(SpellingChecker.programmingTerms);
    final result = checker.check(
      'a.dart',
      'linux firestore img backend google uint exif rects tooltip tmp',
    );

    expect(result.findings, isEmpty);
  });

  const known = {'adaptive', 'landscape', 'test', 'widget', 'swap', 'sap'};
  final checker = SpellingChecker(known);

  test('splits camelCase and snake_case names into known words', () {
    final result = checker.check(
      'a.dart',
      'adaptiveLandscape adaptive_landscape',
    );

    expect(result.findings, isEmpty);
    expect(result.checked, 4);
  });

  test('flags an unknown word with its line and the nearest known word', () {
    final result = checker.check('a.dart', 'widget\n\n// testx');

    expect(result.findings, hasLength(1));
    final finding = result.findings.single;
    expect(finding.word, 'testx');
    expect(finding.location.line, 3);
    expect(finding.suggestion, 'test');
  });

  test('escapes and numbers are no words, their neighbours still are', () {
    final result = checker.check(
      'a.dart',
      r"'test\nwidget\tswap\x41' 0xFFdeadbeef 1e3 12pxx widget2 \nlandsacpe",
    );

    expect(result.findings.map((finding) => finding.word), ['landsacpe']);
  });

  test('a swap of two letters is one edit away', () {
    final result = checker.check('a.dart', 'landsacpe');

    expect(result.findings.single.suggestion, 'landscape');
  });

  test('a word no known word is near has no suggestion', () {
    final result = checker.check('a.dart', 'zzqqxxvv');

    expect(result.findings.single.suggestion, isNull);
  });

  test('short words are not checked', () {
    final result = checker.check('a.dart', 'ab x1');

    expect(result.checked, 0);
    expect(result.findings, isEmpty);
  });

  test('a word matching the known set in any case is known', () {
    final result = checker.check('a.dart', 'WIDGET Widget');

    expect(result.findings, isEmpty);
  });

  test('reads accented words whole, leaving another language\'s alone', () {
    final result = SpellingChecker({'language'}).check(
      'app_en.arb',
      '"languagePortuguese": "Português", "Français", "Período", '
          '"descrição"',
    );

    expect(result.findings.map((finding) => finding.word), ['portuguese']);
  });

  test('leaves keys and certificates in PEM armor alone, the lines after '
      'them keeping their numbers', () {
    final result = SpellingChecker({'begin', 'end', 'private', 'key'}).check(
      'a_test.dart',
      "const key = '''\n"
          '-----BEGIN PRIVATE KEY-----\n'
          'MIIBIjANBgkqhkiGkjbqzw0BAQEF\n'
          'uopaqzxHtfMQHUu+LnPYH/ON\n'
          '-----END PRIVATE KEY-----\n'
          "''';\n"
          "const inline = '-----BEGIN PUBLIC KEY-----\\nMIIBkjbqzw\\n"
          "-----END PUBLIC KEY-----';\n"
          '// landsacpe\n',
    );

    expect(result.findings.map((finding) => finding.word), [
      'const',
      'const',
      'inline',
      'landsacpe',
    ]);
    expect(result.findings.last.location.line, 8);
  });
}
