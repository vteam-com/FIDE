import 'dart:io';

import 'package:fide/models/jsonc_word_list.dart';
import 'package:fide/services/cspell_words.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('JsoncWordList', () {
    const list = JsoncWordList('cSpell.words');

    test('adds words to the array alone, sorted, comments kept', () {
      const text =
          '{\n'
          '    // Editor\n'
          '    "editor.rulers": [120],\n'
          '    "cSpell.words": [\n'
          '        "vteam", // ours\n'
          '        "Ollama",\n'
          '    ],\n'
          '    "words": ["nested"],\n'
          '}\n';

      expect(
        list.write(text, ['texel', 'ollama']),
        '{\n'
        '    // Editor\n'
        '    "editor.rulers": [120],\n'
        '    "cSpell.words": [\n'
        '        "Ollama",\n'
        '        "texel",\n'
        '        "vteam"\n'
        '    ],\n'
        '    "words": ["nested"],\n'
        '}\n',
      );
    });

    test('adds the key at the end of the root object when missing', () {
      const text = '{\n    "a": 1, /* trailing */\n}\n';

      expect(
        list.write(text, ['texel']),
        '{\n    "a": 1,\n    "cSpell.words": [\n        "texel"\n    ] '
        '/* trailing */\n}\n',
      );
      expect(
        list.write('{\n  "a": 1\n}\n', ['texel']),
        '{\n  "a": 1,\n  "cSpell.words": [\n    "texel"\n  ]\n}\n',
      );
    });

    test('creates the object in a blank file', () {
      expect(
        list.write('', ['texel']),
        '{\n  "cSpell.words": [\n    "texel"\n  ]\n}\n',
      );
    });

    test('reads the words of the root key only, and its line', () {
      const text =
          '{\n  "x": {"cSpell.words": ["no"]},\n  "cSpell.words": ["yes"]\n}';

      expect(list.read(text), ['yes']);
      expect(list.lineIn(text), 3);
      expect(list.read('{}'), isEmpty);
    });
  });

  group('CspellWords', () {
    late Directory project;

    setUp(() => project = Directory.systemTemp.createTempSync('fide_cspell_'));
    tearDown(() => project.deleteSync(recursive: true));

    /// The project file at the relative [path].
    File file(String path) => File(p.join(project.path, path));

    /// Writes what adding [words] to the project's list plans.
    void add(List<String> words) {
      for (final MapEntry(key: path, value: text)
          in const CspellWords().added(project.path, words).entries) {
        File(path)
          ..createSync(recursive: true)
          ..writeAsStringSync(text);
      }
    }

    test('writes to a new cspell.json without VS Code settings', () {
      add(['texel']);

      expect(
        file('cspell.json').readAsStringSync(),
        '{\n  "version": "0.2",\n  "words": [\n    "texel"\n  ]\n}\n',
      );
      expect(const CspellWords().read(project.path), {'texel'});
    });

    test("writes to VS Code's settings when the project has them", () {
      file('.vscode/settings.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{\n  "editor.rulers": [120]\n}\n');

      add(['texel']);

      expect(file('cspell.json').existsSync(), isFalse);
      expect(
        file('.vscode/settings.json').readAsStringSync(),
        contains('"cSpell.words": [\n    "texel"\n  ]'),
      );
    });

    test("writes to the project's cSpell configuration first", () {
      file('.vscode/settings.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{}\n');
      file('cspell.config.yaml').writeAsStringSync('words:\n  - zeta\n');

      add(['Alpha']);

      expect(
        file('cspell.config.yaml').readAsStringSync(),
        'words:\n  - Alpha\n  - zeta\n',
      );
      expect(const CspellWords().read(project.path), {'alpha', 'zeta'});
    });
  });
}
