import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/services/spelling_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_spelling_');
  });
  tearDown(() => project.deleteSync(recursive: true));

  /// Writes [content] at the project-relative [path].
  void write(String path, String content) => File(p.join(project.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  test('reports unknown words of lib and test, and scores the rest', () {
    write('lib/a.dart', 'class Widget {}\n// the adaptive landsacpe here\n');
    write('test/a_test.dart', 'void main() {}\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.findings.map((finding) => finding.word), ['landsacpe']);
    expect(report.findings.single.location.line, 2);
    expect(report.findings.single.suggestion, 'landscape');
    expect(report.score, lessThan(AppMetric.maxScore));
  });

  test("the words of cSpell's configuration and VS Code settings count", () {
    write('lib/a.dart', '// testx, Firebase and ollama here, not zorgle\n');
    write(
      'cspell.json',
      '{\n  "words": ["testx"],\n  "ignoreWords": ["firebase"]\n}\n',
    );
    write(
      '.vscode/settings.json',
      '{\n  // VS Code keeps comments\n  "cSpell.words": [\n    "Ollama",\n  ],\n}\n',
    );

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.misspelled, ['zorgle']);
  });

  test("Dart's keywords are known words", () {
    write('lib/a.dart', 'typedef A = int;\n// rethrow, covariant, mixin\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.findings, isEmpty);
  });

  test("a YAML cSpell configuration's words count", () {
    write('lib/a.dart', '// testx here\n');
    write('cspell.config.yaml', 'version: "0.2"\nwords:\n  - testx\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.findings, isEmpty);
  });

  test('generated localizations are not checked, as they are not English', () {
    write('lib/l10n/generated/app_localizations_fr.dart', '// votre supprim\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.findings, isEmpty);
    expect(report.wordsChecked, 0);
  });

  test('files whose header says they are generated are not checked', () {
    write(
      'lib/models/version.dart',
      '// GENERATED FILE. DO NOT EDIT.\n\n// landsacpe\nconst x = 1;\n',
    );
    write(
      'lib/models/deps.dart',
      '// Copyright\n// GENERATED CODE - DO NOT MODIFY BY HAND\n// landsacpe\n',
    );
    write('lib/a.dart', '// Generated in a landsacpe\nconst y = 2;\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.findings.map((finding) => finding.location.path), [
      endsWith('a.dart'),
    ]);
  });

  test('names the project calls into but does not declare are skipped', () {
    write('pubspec.yaml', 'name: paint\n');
    write(
      'lib/a.dart',
      "import 'package:staggerd_grid/staggerd_grid.dart';\n"
          "import 'package:paint/servcies/loader.dart';\n"
          'class Page extends Basse {\n'
          '  @override\n'
          '  void onTapp() => StaggerdGrid(celCount: 2);\n'
          '  void loadDta() => loadDta();\n'
          '}\n',
    );

    final report = const SpellingAnalyzer().analyze(project.path);

    // The package's grid, its parameter and the overridden method are
    // not the project's; its own misspelled method and folder are
    expect(report.misspelled, unorderedEquals(['dta', 'servcies']));
  });

  test('the English template ARB is checked, other locales are not', () {
    write('l10n.yaml', 'arb-dir: lib/l10n\ntemplate-arb-file: app_en.arb\n');
    write('lib/l10n/app_en.arb', '{\n  "title": "The landsacpe"\n}\n');
    write('lib/l10n/app_fr.arb', '{\n  "title": "Le paysage"\n}\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.findings.map((finding) => finding.word), ['landsacpe']);
    expect(p.basename(report.findings.single.location.path), 'app_en.arb');
    expect(report.findings.single.location.line, 2);
  });

  test('a template ARB in another language is not checked', () {
    write('l10n.yaml', 'arb-dir: lib/l10n\ntemplate-arb-file: app_fr.arb\n');
    write('lib/l10n/app_fr.arb', '{\n  "title": "Le paysage"\n}\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.findings, isEmpty);
  });

  test('a project with no words scores the maximum', () {
    const report = SpellingReport(
      rootPath: '/p',
      wordsChecked: 0,
      distinctWords: 0,
      appDistinctWords: 0,
      findings: [],
    );

    expect(report.score, AppMetric.maxScore);
  });

  test("the score counts the app's words alone, the tests' apart", () {
    write('lib/a.dart', '// the adaptive landscape\n');
    write('test/a_test.dart', '// the landsacpe test\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.misspelled, ['landsacpe']);
    expect(report.appMisspelled, isEmpty);
    expect(report.testMisspelled, ['landsacpe']);
    expect(report.score, AppMetric.maxScore);
  });

  test('a word written in the app and the tests is the app\'s', () {
    write('lib/a.dart', '// the landsacpe\n');
    write('test/a_test.dart', '// the landsacpe test\n');

    final report = const SpellingAnalyzer().analyze(project.path);

    expect(report.appMisspelled, ['landsacpe']);
    expect(report.testMisspelled, isEmpty);
    expect(report.score, lessThan(AppMetric.maxScore));
  });

  test('off the UI thread, reports as on it, run after run', () async {
    write('lib/a.dart', '// the adaptive landsacpe here\n');
    const analyzer = SpellingAnalyzer();

    final first = await analyzer.analyzeOffThread(project.path);
    write('lib/b.dart', '// another landsacpe\n');
    final second = await analyzer.analyzeOffThread(project.path);

    expect(first.findings.single.suggestion, 'landscape');
    expect(second.findings, hasLength(2));
    expect(
      second.findings.map((finding) => finding.suggestion),
      everyElement('landscape'),
    );
    expect(second.score, analyzer.analyze(project.path).score);
  });
}
