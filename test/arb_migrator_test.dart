import 'dart:convert';
import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/services/arb_migrator.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_code_formatter.dart';

/// `dart analyze` output reporting one error.
const String _oneError = '  error - lib/main.dart:1:1 - Broken - broken_code\n';

/// The hand-written extension fCheck lists in the generated class.
const String _extensionMember = 'extension L10nContext';

/// The generated localizations class, with a hand-written extension.
const String _generatedClass = '''
import 'package:flutter/widgets.dart';

abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = locale;

  final String localeName;

  static AppLocalizations? of(BuildContext context) => null;

  String get hello;

  String greet(String name);
}

/// Shorthand for the lookups.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
''';

/// The English translations, as Dart.
const String _english = r'''
import 'app_localizations.dart';

class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get hello => 'Hello';

  @override
  String greet(String name) {
    return 'Hi $name';
  }
}
''';

/// The French translations, as Dart.
const String _french = r'''
import 'app_localizations.dart';

class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get hello => 'Bonjour';

  @override
  String greet(String name) {
    return 'Salut $name';
  }
}
''';

/// A file of the app using the hand-written extension.
const String _caller = '''
import 'package:flutter/widgets.dart';

import 'l10n/app_localizations.dart';

String title(BuildContext context) => context.l10n.hello;
''';

/// The template ARB file before the migration, its metadata to keep.
const String _templateArb = '''
{
  "@@locale": "en",
  "@greet": {"description": "Greets someone"}
}
''';

/// `dart analyze` reporting, run after run, the error counts of [_counts].
class _CountingAnalyzer extends DartAnalyzer {
  _CountingAnalyzer(this._counts) : super(const ProcessRunner());

  final List<int> _counts;

  /// How many times the project was analyzed.
  int runs = 0;

  @override
  Future<DartAnalysis> analyze(
    String projectPath, {
    Future<void>? stop,
  }) async =>
      DartAnalysis.parse(_oneError * _counts[runs++], rootPath: projectPath);
}

/// `flutter gen-l10n` writing [generatedFile] each time it runs.
class _RecordingGenerator extends L10nGenerator {
  _RecordingGenerator(this.generatedFile)
    : super(const ProcessRunner(), arb: diskArb);

  /// The file each run writes.
  final String generatedFile;

  /// How many times the classes were generated.
  int runs = 0;

  @override
  Future<void> generateClasses(String projectPath) async {
    runs++;
    await File(generatedFile).writeAsString('// generated\n');
  }
}

void main() {
  late Directory project;
  late String l10nDir;

  String fileAt(String relative) => p.join(project.path, relative);

  void write(String relative, String content) => File(fileAt(relative))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  String read(String relative) => File(fileAt(relative)).readAsStringSync();

  Map<String, dynamic> readArb(String relative) =>
      jsonDecode(read(relative)) as Map<String, dynamic>;

  fcheck.LocalizationSync syncOf({
    List<String> handWritten = const [_extensionMember],
  }) => fcheck.LocalizationSync(
    generatedFilePath: p.join(l10nDir, 'app_localizations.dart'),
    templateArbPath: p.join(l10nDir, 'app_en.arb'),
    outputClass: 'AppLocalizations',
    generatedOnlyKeys: const ['hello', 'greet'],
    handWrittenMembers: handWritten,
  );

  ArbMigrator migratorWith(DartAnalyzer analyzer, L10nGenerator generator) =>
      ArbMigrator(
        analyzer,
        diskConfig,
        generator,
        const FakeCodeFormatter(),
        arb: diskArb,
        walker: diskWalker,
      );

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_arb_migrator_');
    l10nDir = p.join(project.path, 'lib', 'l10n');
    write('pubspec.yaml', 'name: sample\n');
    write('lib/l10n/app_localizations.dart', _generatedClass);
    write('lib/l10n/app_localizations_en.dart', _english);
    write('lib/l10n/app_localizations_fr.dart', _french);
    write('lib/l10n/app_en.arb', _templateArb);
    write('lib/main.dart', _caller);
  });
  tearDown(() => project.deleteSync(recursive: true));

  test('writes every locale to ARB and moves the hand-written code', () async {
    final generator = _RecordingGenerator(
      fileAt('lib/l10n/app_localizations_de.dart'),
    );

    final migration = await migratorWith(
      _CountingAnalyzer([0, 0]),
      generator,
    ).migrate(project.path, syncOf());

    expect(migration.keys, 2);
    expect(migration.locales, unorderedEquals(['en', 'fr']));
    expect(migration.movedCode, [_extensionMember]);
    expect(
      migration.changedFiles,
      unorderedEquals([
        fileAt('lib/main.dart'),
        fileAt('lib/l10n/app_localizations_extensions.dart'),
      ]),
    );
    expect(generator.runs, 1);

    final english = readArb('lib/l10n/app_en.arb');
    expect(english['hello'], 'Hello');
    expect(english['greet'], 'Hi {name}');
    expect(english['@greet'], {
      'description': 'Greets someone',
      'placeholders': {
        'name': {'type': 'String'},
      },
    });
    final french = readArb('lib/l10n/app_fr.arb');
    expect(french, {
      '@@locale': 'fr',
      'hello': 'Bonjour',
      'greet': 'Salut {name}',
    });

    final moved = read('lib/l10n/app_localizations_extensions.dart');
    expect(moved, contains("import 'app_localizations.dart';"));
    expect(moved, contains('extension L10nContext on BuildContext'));
    final caller = read('lib/main.dart');
    expect(
      caller,
      contains('package:sample/l10n/app_localizations_extensions.dart'),
    );
    expect(caller, contains('context.l10n.hello'));
  });

  test(
    'moves nothing and changes no caller without hand-written code',
    () async {
      final migration = await migratorWith(
        _CountingAnalyzer([0, 0]),
        _RecordingGenerator(fileAt('lib/l10n/app_localizations.dart')),
      ).migrate(project.path, syncOf(handWritten: const []));

      expect(migration.changedFiles, isEmpty);
      expect(migration.movedCode, isEmpty);
      expect(
        File(fileAt('lib/l10n/app_localizations_extensions.dart')).existsSync(),
        isFalse,
      );
      expect(read('lib/main.dart'), _caller);
      expect(readArb('lib/l10n/app_fr.arb')['hello'], 'Bonjour');
    },
  );

  test('undoes every change when the project gains analyzer errors', () async {
    final generatedSince = fileAt('lib/l10n/app_localizations_de.dart');

    await expectLater(
      migratorWith(
        _CountingAnalyzer([1, 2]),
        _RecordingGenerator(generatedSince),
      ).migrate(project.path, syncOf()),
      throwsA(
        isA<Exception>().having(
          (e) => '$e',
          'message',
          allOf(contains('Migration undone'), contains('1 more')),
        ),
      ),
    );

    expect(read('lib/l10n/app_en.arb'), _templateArb);
    expect(File(fileAt('lib/l10n/app_fr.arb')).existsSync(), isFalse);
    expect(read('lib/main.dart'), _caller);
    expect(read('lib/l10n/app_localizations.dart'), _generatedClass);
    expect(
      File(fileAt('lib/l10n/app_localizations_extensions.dart')).existsSync(),
      isFalse,
    );
    expect(File(generatedSince).existsSync(), isFalse);
  });

  test('refuses keys that are not plain strings, writing nothing', () async {
    write('lib/l10n/app_localizations_fr.dart', r'''
import 'app_localizations.dart';

class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get hello => 'Bonjour';

  @override
  String greet(String name) => 'Salut ${name.toUpperCase()}';
}
''');
    final analyzer = _CountingAnalyzer([0, 0]);

    await expectLater(
      migratorWith(
        analyzer,
        _RecordingGenerator(fileAt('lib/l10n/app_localizations.dart')),
      ).migrate(project.path, syncOf()),
      throwsA(
        isA<Exception>().having(
          (e) => '$e',
          'message',
          allOf(contains('manual move'), contains('greet')),
        ),
      ),
    );
    expect(analyzer.runs, 0);
    expect(read('lib/l10n/app_en.arb'), _templateArb);
  });

  test("needs the template locale's Dart translations", () async {
    File(fileAt('lib/l10n/app_localizations_en.dart')).deleteSync();

    await expectLater(
      migratorWith(
        _CountingAnalyzer([0, 0]),
        _RecordingGenerator(fileAt('lib/l10n/app_localizations.dart')),
      ).migrate(project.path, syncOf()),
      throwsA(
        isA<Exception>().having(
          (e) => '$e',
          'message',
          contains('No app_localizations_en.dart'),
        ),
      ),
    );
  });

  test('needs a template ARB name telling its locale', () async {
    write('l10n.yaml', 'template-arb-file: strings.arb\n');

    await expectLater(
      migratorWith(
        _CountingAnalyzer([0, 0]),
        _RecordingGenerator(fileAt('lib/l10n/app_localizations.dart')),
      ).migrate(project.path, syncOf()),
      throwsA(
        isA<Exception>().having(
          (e) => '$e',
          'message',
          contains('Unexpected template ARB name strings.arb'),
        ),
      ),
    );
  });
}
