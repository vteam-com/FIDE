import 'dart:io';

import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/services/cspell_words.dart';
import 'package:fide/services/external_names.dart';
import 'package:fide/services/kept_isolate.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/spelling_checker.dart';
import 'package:fide/services/spelling_ignores.dart';
import 'package:list_english_words/list_english_words.dart';

/// Checks the spelling of a project's Dart code in `lib` and `test`: the
/// words of its names, comments and strings that no English or programming
/// word nor Dart keyword matches, nor a word the project accepts in cSpell's lists
/// ([CspellWords]), shared with VS Code.
/// The names it calls into in the SDK and other packages
/// ([ExternalNames]) are left out, as the project can't rename them, and
/// the places an `// ignore: fcheck_spelling` comment skips
/// ([SpellingIgnores]), such as dummy keys in a test.
///
/// Reads the files synchronously: [analyzeOffThread] runs it off the UI
/// thread.
class SpellingAnalyzer {
  /// Folders of the project whose Dart files are checked.
  static const List<String> checkedFolders = [
    ProjectPaths.libFolder,
    ProjectPaths.testFolder,
  ];

  /// Creates the analyzer.
  const SpellingAnalyzer();

  /// The words every project knows: English's, the programming terms and
  /// Dart's keywords, all of them, as `typedef` and `rethrow`; built once
  /// per isolate.
  static final Set<String> _commonWords = {
    ...list_english_words,
    ...SpellingChecker.programmingTerms,
    for (final keyword in Keyword.values) keyword.lexeme,
  };

  /// The checker of the last run in this isolate, with the project's own
  /// words it knows besides [_commonWords]: kept while they stay the same,
  /// so a kept isolate ([KeptIsolate]) builds the known words and suggests
  /// a correction of each unknown word once, not at every check.
  static ({Set<String> projectWords, SpellingChecker checker})? _lastChecker;

  /// A checker knowing [_commonWords] and [projectWords], the project's
  /// own: the last one, when they are the same.
  static SpellingChecker _checkerKnowing(Set<String> projectWords) {
    if (_lastChecker case (:final checker, projectWords: final kept)
        when kept.length == projectWords.length &&
            kept.containsAll(projectWords)) {
      return checker;
    }
    final checker = SpellingChecker({..._commonWords, ...projectWords});
    _lastChecker = (projectWords: projectWords, checker: checker);
    return checker;
  }

  /// The isolate the checks run in, off the UI thread, keeping their
  /// known words and suggestions from one check to the next; kept for the
  /// app's life.
  static final KeptIsolate _isolate = KeptIsolate('Spelling check');

  /// [analyze], run in an isolate kept for it, off the UI thread.
  Future<SpellingReport> analyzeOffThread(String projectPath) =>
      _isolate.run(() => analyze(projectPath));

  /// The spelling report of the project at [projectPath].
  SpellingReport analyze(String projectPath) {
    final checker = _checkerKnowing(const CspellWords().read(projectPath));
    var checked = 0;
    final words = <String>{};
    final appWords = <String>{};
    final findings = <SpellingFinding>[];
    final contents = readChecked(projectPath);
    final external = externalNames(projectPath, contents);
    for (final MapEntry(key: path, value: text) in contents.entries) {
      final skipped = skippedLines(path, text);
      if (skipped == null) continue;
      final result = checker.check(
        path,
        text,
        external: external,
        skipped: skipped,
      );
      checked += result.checked;
      words.addAll(result.words);
      if (!SpellingReport.isTestPath(projectPath, path)) {
        appWords.addAll(result.words);
      }
      findings.addAll(result.findings);
    }
    return SpellingReport(
      rootPath: projectPath,
      wordsChecked: checked,
      distinctWords: words.length,
      appDistinctWords: appWords.length,
      findings: findings,
    );
  }

  /// The 1-based lines of [text], the file at [path], the check skips, as
  /// [SpellingIgnores] tells for a Dart file; null when it skips the whole
  /// file. An ARB file holds no comment, so nothing of it is skipped.
  static Set<int>? skippedLines(String path, String text) =>
      fileExtensionOf(path) == FileExtension.dart
      ? SpellingIgnores.skippedLines(path, text)
      : const {};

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
    final config = ProjectConfigReader.l10nConfigIn(projectPath);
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
  static List<String> dartFiles(String projectPath) =>
      ParsedSourceFile.handWritten(projectPath, checkedFolders);
}
