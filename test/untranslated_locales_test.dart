import 'dart:convert';
import 'dart:io';

import 'package:fide/models/untranslated_locales.dart';
import 'package:fide/services/code_review.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

void main() {
  final project = useTempDir('fide_untranslated_');

  setUp(() {
    File(p.join(project().path, 'pubspec.yaml')).writeAsStringSync(
      'name: demo\ndependencies:\n  flutter:\n    sdk: flutter\n'
      'flutter:\n  generate: true\n',
    );
    void arb(String locale, Map<String, Object> content) => writeFile(
      p.join(project().path, 'lib', 'l10n', 'app_$locale.arb'),
      jsonEncode(content),
    );
    arb('en', {
      '@@locale': 'en',
      'appTitle': 'Fala',
      '@appTitle': {'description': 'App name. DO NOT TRANSLATE.'},
      'hello': 'Hello',
      'stop': 'Stop',
    });
    // Missing appTitle and stop, hello still in English
    arb('es', {'@@locale': 'es', 'hello': 'Hello'});
  });

  test('fCheck leaves out the keys marked not to translate', () async {
    final metrics = await const CodeReview().analyze(project().path);

    expect(untranslatedLocalesByKey(metrics), {
      'hello': {'es'},
      'stop': {'es'},
    });
  });
}
