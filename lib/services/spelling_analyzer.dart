import 'dart:io';

import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/services/cspell_words.dart';
import 'package:fide/services/external_names.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/spelling_checker.dart';
import 'package:list_english_words/list_english_words.dart';
import 'package:path/path.dart' as p;

/// Checks the spelling of a project's Dart code in `lib` and `test`: the
/// words of its names, comments and strings that no English or programming
/// word nor Dart keyword matches, nor a word the project accepts in cSpell's lists
/// ([CspellWords]), shared with VS Code.
/// The names it calls into in the SDK and other packages
/// ([ExternalNames]) are left out, as the project can't rename them.
///
/// Reads the files synchronously, so run it with `Isolate.run`.
class SpellingAnalyzer {
  /// Folders of the project whose Dart files are checked.
  static const List<String> checkedFolders = ['lib', 'test'];

  /// Creates the analyzer.
  const SpellingAnalyzer();

  /// The spelling report of the project at [projectPath].
  SpellingReport analyze(String projectPath) {
    final checker = SpellingChecker({
      ...list_english_words,
      ...SpellingChecker.programmingTerms,
      // Dart's keywords, all of them, as `typedef` and `rethrow`
      for (final keyword in Keyword.values) keyword.lexeme,
      ...CspellWords.read(projectPath),
    });
    var checked = 0;
    final words = <String>{};
    final findings = <SpellingFinding>[];
    final contents = readChecked(projectPath);
    final external = externalNames(projectPath, contents);
    for (final MapEntry(key: path, value: text) in contents.entries) {
      final result = checker.check(path, text, external: external);
      checked += result.checked;
      words.addAll(result.words);
      findings.addAll(result.findings);
    }
    return SpellingReport(
      rootPath: projectPath,
      wordsChecked: checked,
      distinctWords: words.length,
      findings: findings,
    );
  }

  /// The content of each of [checkedFiles], by path.
  static Map<String, String> readChecked(String projectPath) => {
    for (final path in checkedFiles(projectPath))
      path: File(path).readAsStringSync(),
  };

  /// The names the Dart files [contents] of the project at [projectPath]
  /// call into without declaring them, which the check and Fix Word leave
  /// alone.
  static Set<String> externalNames(
    String projectPath,
    Map<String, String> contents,
  ) => ExternalNames.of(
    contents,
    ownPackage: ProjectConfigReader.packageNameIn(projectPath),
  );

  /// The files whose words are checked: the Dart files of the checked
  /// folders, leaving out generated ones and those in skipped folders,
  /// and the template ARB file when it is English, its text the one users
  /// read.
  static List<String> checkedFiles(String projectPath) => [
    ...dartFiles(projectPath),
    ?englishTemplateArb(projectPath),
  ];

  /// The path of the template ARB file of the project at [projectPath],
  /// as its `l10n.yaml` names it, when it exists and is English, the
  /// language of the known words; null otherwise.
  static String? englishTemplateArb(String projectPath) {
    final yaml = File(p.join(projectPath, L10nConfig.fileName));
    final config = yaml.existsSync()
        ? L10nConfig.parse(yaml.readAsStringSync())
        : const L10nConfig();
    final locale = config.templateParts?.locale;
    final template = File(config.templatePathIn(projectPath));
    final isEnglish =
        locale == englishLanguage ||
        (locale?.startsWith('${englishLanguage}_') ?? false);
    return isEnglish && template.existsSync() ? template.path : null;
  }

  /// The language code of the known words.
  static const String englishLanguage = 'en';

  /// The Dart files of the checked folders, leaving out generated ones and
  /// those in skipped folders.
  static List<String> dartFiles(String projectPath) => [
    for (final folder in checkedFolders)
      if (Directory(p.join(projectPath, folder)).existsSync())
        for (final entity in Directory(
          p.join(projectPath, folder),
        ).listSync(recursive: true, followLinks: false))
          if (entity is File &&
              entity.path.endsWith(ProjectFiles.dartExtension) &&
              !_isSkipped(p.relative(entity.path, from: projectPath)) &&
              !ParsedSourceFile.isGenerated(entity.path) &&
              !_isGeneratedLocalizations(entity.path))
            entity.path,
  ];

  /// Whether the file at [path] is generated localizations, whose words
  /// are the translated languages', not English.
  static bool _isGeneratedLocalizations(String path) {
    final name = p.basename(path);
    return name.startsWith('app_localizations') ||
        p.split(path).contains('generated');
  }

  /// Whether any folder of the relative [path] is skipped.
  static bool _isSkipped(String path) =>
      p.split(path).any(ProjectFiles.isSkipped);
}
