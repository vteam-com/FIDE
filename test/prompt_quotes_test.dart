import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/services/prompt_quotes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('prompt_quotes');
    addTearDown(() => project.deleteSync(recursive: true));
    File(p.join(project.path, 'lib', 'cart.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        [for (var line = 1; line <= 300; line++) 'line $line'].join('\n'),
      );
  });

  /// [text] with the code it quotes, read from the project.
  Future<String> quoted(String text) => PromptQuotes.withCode(
    text,
    project.path,
    (path) => File(path).readAsString(),
  );

  test('writes a quote of one line or of several', () {
    expect(PromptQuotes.of('lib/cart.dart', 12, 30), 'lib/cart.dart:12-30');
    expect(PromptQuotes.of('lib/cart.dart', 12, 12), 'lib/cart.dart:12');
  });

  test('sends the lines a prompt quotes with it', () async {
    expect(
      await quoted('lib/cart.dart:2-3 explain this'),
      'lib/cart.dart:2-3 explain this\n\n'
      'line 2\nline 3\n'
      '[Lines 2 to 3 of 300 of lib/cart.dart.]',
    );
    expect(
      await quoted('what does lib/cart.dart:7 do?'),
      endsWith('\n\nline 7\n[Lines 7 to 7 of 300 of lib/cart.dart.]'),
    );
  });

  test('cuts a long quote', () async {
    final text = await quoted('lib/cart.dart:1-300');

    expect(text, contains('line ${AppMetric.aiQuotedLinesMax}\n'));
    expect(text, isNot(contains('line ${AppMetric.aiQuotedLinesMax + 1}\n')));
    expect(
      text,
      endsWith(
        '[Lines 1 to ${AppMetric.aiQuotedLinesMax} of 300 of '
        'lib/cart.dart.]',
      ),
    );
  });

  test('leaves out what no project file holds', () async {
    for (final text in [
      'no quote here',
      'lib/missing.dart:3',
      '../outside.dart:1',
      'lib/cart.dart:400',
    ]) {
      expect(await quoted(text), text);
    }
  });
}
