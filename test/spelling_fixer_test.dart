import 'dart:io';

import 'package:fide/services/spelling_fixer.dart';
import 'package:fide/services/spelling_ignores.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_fixer_');
    File(p.join(project.path, 'lib', 'a.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        "// avaiable here, Avaiable too, avaiables stays\n"
        "bool isAvaiable = true;\n"
        "const x = 'AVAIABLE';\n",
      );
  });
  tearDown(() => project.deleteSync(recursive: true));

  test(
    'replaces whole words and camelCase parts, keeping their casing',
    () async {
      final changed = await const SpellingFixer(
        reader: diskReader,
        config: diskConfig,
      ).plan(project.path, 'avaiable', 'available');

      expect(changed, hasLength(1));
      expect(
        changed.values.single,
        "// available here, Available too, avaiables stays\n"
        "bool isAvailable = true;\n"
        "const x = 'AVAILABLE';\n",
      );
    },
  );

  test(
    'names of other packages keep their spelling, so calls still work',
    () async {
      File(p.join(project.path, 'lib', 'b.dart')).writeAsStringSync(
        "import 'package:pickers/pickers.dart';\n"
        'final avaiableColor = AvaiablePicker(showAvaiable: true);\n',
      );

      final changed = await const SpellingFixer(
        reader: diskReader,
        config: diskConfig,
      ).plan(project.path, 'avaiable', 'available');

      expect(
        changed[p.join(project.path, 'lib', 'b.dart')],
        "import 'package:pickers/pickers.dart';\n"
        'final availableColor = AvaiablePicker(showAvaiable: true);\n',
      );
    },
  );

  test('a file without the word is left out', () async {
    final changed = await const SpellingFixer(
      reader: diskReader,
      config: diskConfig,
    ).plan(project.path, 'zzzz', 'x');

    expect(changed, isEmpty);
  });

  test('a place the check skips keeps its spelling', () async {
    File(p.join(project.path, 'lib', 'a.dart')).writeAsStringSync(
      'bool avaiable = true;\n'
      "${SpellingIgnores.comment}\n"
      "const key = '''\n"
      'avaiable\n'
      "''';\n",
    );

    final changed = await const SpellingFixer(
      reader: diskReader,
      config: diskConfig,
    ).plan(project.path, 'avaiable', 'available');

    expect(changed.values.single, startsWith('bool available = true;\n'));
    expect(changed.values.single, contains('\navaiable\n'));
  });

  test('a key in PEM armor keeps its text', () async {
    File(p.join(project.path, 'lib', 'a.dart')).writeAsStringSync(
      'bool avaiable = true;\n'
      "const key = '-----BEGIN PUBLIC KEY-----\\navaiable\\n"
      "-----END PUBLIC KEY-----';\n",
    );

    final changed = await const SpellingFixer(
      reader: diskReader,
      config: diskConfig,
    ).plan(project.path, 'avaiable', 'available');

    expect(changed.values.single, startsWith('bool available = true;\n'));
    expect(changed.values.single, contains('\\navaiable\\n'));
  });
}
