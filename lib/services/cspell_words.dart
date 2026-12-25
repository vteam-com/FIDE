import 'dart:io';

import 'package:fide/models/file_extension.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/models/jsonc_word_list.dart';
import 'package:fide/models/yaml_map.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

/// The words a project accepts as right, kept where cSpell, VS Code's
/// Code Spell Checker, keeps them, so FIDE, VS Code and the `cspell`
/// command line agree: the `words` of the project's cSpell configuration
/// file (`cspell.json` and its variants), and the `cSpell.words` of its
/// `.vscode/settings.json`, which only VS Code reads.
///
/// [added] adds to the configuration file when the project has one, else
/// to the VS Code settings when the project has a `.vscode` folder, else
/// to a new `cspell.json`, the file every tool reading cSpell's settings
/// reads.
class CspellWords {
  /// Creates the reader of the word lists, planning what is added to them.
  const CspellWords();

  /// The configuration file names cSpell looks for, in its order.
  static const List<String> configNames = [
    '.cspell.json',
    newConfigName,
    '.cSpell.json',
    'cSpell.json',
    '.cspell.jsonc',
    'cspell.jsonc',
    'cspell.config.json',
    'cspell.config.jsonc',
    'cspell.config.yaml',
    'cspell.config.yml',
    'cspell.yaml',
    'cspell.yml',
  ];

  /// The configuration file a project without one gets.
  static const String newConfigName = 'cspell.json';

  /// The VS Code settings file, relative to the project.
  static const String vscodeSettings = '.vscode/settings.json';

  /// The key of the words in a cSpell configuration file.
  static const JsoncWordList _configWords = JsoncWordList('words');

  /// The key of the words ignored without being listed as right, which
  /// count as accepted too.
  static const JsoncWordList _configIgnored = JsoncWordList('ignoreWords');

  /// The key of the words in VS Code's settings.
  static const JsoncWordList _settingsWords = JsoncWordList('cSpell.words');

  /// The key of the ignored words in VS Code's settings.
  static const JsoncWordList _settingsIgnored = JsoncWordList(
    'cSpell.ignoreWords',
  );

  /// The version a new configuration file declares, as cSpell writes it.
  static const String _newConfigVersion = '0.2';

  /// Extensions of the YAML configuration files.
  static const Set<String> _yamlExtensions = {
    FileExtension.yaml,
    FileExtension.yml,
  };

  /// The words the project at [projectPath] accepts, lowercase, from its
  /// cSpell configuration file and its VS Code settings.
  Set<String> read(String projectPath) {
    final config = configFile(projectPath);
    final settings = ProjectConfigReader.readIfExistsSync(
      p.join(projectPath, vscodeSettings),
    );
    return {
      if (config != null) ..._wordsOfConfig(config),
      if (settings != null) ...[
        ..._settingsWords.read(settings),
        ..._settingsIgnored.read(settings),
      ],
    }.map((word) => word.toLowerCase()).toSet();
  }

  /// The file [target] gives for the project at [projectPath], by path,
  /// with [words] added to its list (see the class), each once, sorted;
  /// nothing is written.
  Map<String, String> added(String projectPath, Iterable<String> words) {
    final path = target(projectPath);
    final text = ProjectConfigReader.readIfExistsSync(path) ?? '';
    return {
      path: _isYaml(path)
          ? _addToYaml(text, words)
          : p.basename(path) == p.basename(vscodeSettings)
          ? _settingsWords.write(text, words)
          : _configWords.write(
              text.trim().isEmpty
                  ? '{\n$jsonIndent"version": '
                        '"$_newConfigVersion"\n}\n'
                  : text,
              words,
            ),
    };
  }

  /// The project's cSpell configuration file; null without one.
  File? configFile(String projectPath) {
    for (final name in configNames) {
      final file = File(p.join(projectPath, name));
      if (file.existsSync()) return file;
    }
    return null;
  }

  /// The 1-based line the words start at in the file [path], [target]'s;
  /// the first line when the file lists none yet.
  int lineIn(String path) {
    final text = File(path).readAsStringSync();
    if (_isYaml(path)) return 1;
    final list = p.basename(path) == p.basename(vscodeSettings)
        ? _settingsWords
        : _configWords;
    return list.lineIn(text) ?? 1;
  }

  /// The file [added] adds to for the project at [projectPath], which
  /// may not exist yet.
  String target(String projectPath) {
    final config = configFile(projectPath);
    if (config != null) return config.path;
    final settings = p.join(projectPath, vscodeSettings);
    return Directory(p.dirname(settings)).existsSync()
        ? settings
        : p.join(projectPath, newConfigName);
  }

  /// The accepted words of the configuration [file].
  static List<String> _wordsOfConfig(File file) {
    final text = file.readAsStringSync();
    if (!_isYaml(file.path)) {
      return [..._configWords.read(text), ..._configIgnored.read(text)];
    }
    final yaml = yamlMapOf(text);
    if (yaml == null) return const [];
    return [
      for (final key in [_configWords.key, _configIgnored.key])
        if (yaml[key] case final YamlList list) ...list.whereType<String>(),
    ];
  }

  /// The YAML configuration [text] with [words] added to its `words`.
  static String _addToYaml(String text, Iterable<String> words) {
    final yaml = yamlMapOf(text);
    final editor = YamlEditor(text);
    if (yaml == null) {
      editor.update([], {
        _configWords.key: JsoncWordList.merged([...words]),
      });
      return editor.toString();
    }
    final existing = yaml[_configWords.key] is YamlList
        ? (yaml[_configWords.key] as YamlList).whereType<String>()
        : const <String>[];
    editor.update([
      _configWords.key,
    ], JsoncWordList.merged([...existing, ...words]));
    return editor.toString();
  }

  /// Whether the file at [path] is a YAML configuration file.
  static bool _isYaml(String path) =>
      _yamlExtensions.contains(fileExtensionOf(path));
}
