import 'dart:convert';
import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/arb_keys.dart';
import 'package:fide/models/arb_message.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/services/code_review.dart';
import 'package:fide/services/hardcoded_string_finder.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/string_localizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_code_formatter.dart';
import 'fake_source_writer.dart';

/// A screen with a string to localize, one with braces, and one shown
/// where no `BuildContext` is.
const String _home = '''
import 'package:flutter/material.dart';

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [Text('Good morning'), Text('Use {braces} here')],
  );
}

final banner = Text('Outside any build');
''';

/// The template ARB file of the project, before any string is localized.
const String _templateArb = '{"@@locale": "en"}\n';

/// `flutter gen-l10n` doing nothing, counting its runs.
class _CountingGenerator extends L10nGenerator {
  _CountingGenerator() : super(const ProcessRunner(), arb: diskArb);

  /// How many times the classes were generated.
  int runs = 0;

  @override
  Future<void> generateClasses(String projectPath) async => runs++;
}

/// The site of [literal] in [content], as fCheck reports it.
fcheck.HardcodedStringSite _siteOf(
  String content,
  String literal, {
  List<String> textParts = const [],
  List<String> interpolations = const [],
  String? buildContextName = 'context',
  String? calleeName = 'Text',
  String? argumentName,
  List<int> constKeywordOffsets = const [],
}) => fcheck.HardcodedStringSite(
  offset: content.indexOf(literal),
  length: literal.length,
  textParts: textParts.isEmpty
      ? [literal.substring(1, literal.length - 1)]
      : textParts,
  interpolations: interpolations,
  isWidgetOutput: true,
  buildContextName: buildContextName,
  calleeName: calleeName,
  argumentName: argumentName,
  constKeywordOffsets: constKeywordOffsets,
);

/// [site] in the file `/p/lib/page.dart`.
HardcodedString _string(fcheck.HardcodedStringSite site) =>
    HardcodedString(path: '/p/lib/page.dart', line: 1, site: site);

void main() {
  group('ArbMessage', () {
    test('turns interpolations into named placeholders', () {
      const content = r"Text('Error: $error in ${file.name}')";
      final message = ArbMessage.fromSite(
        _siteOf(
          content,
          r"'Error: $error in ${file.name}'",
          textParts: ['Error: ', ' in ', ''],
          interpolations: ['error', 'file.name'],
        ),
      );

      expect(message.text, 'Error: {error} in {name}');
      expect(
        message.lookup('l10n', 'errorIn'),
        'l10n.errorIn(error, file.name)',
      );
      expect(message.keyBase, 'errorIn');
      expect(message.metadata.keys, ['placeholders']);
    });

    test('cannot express text with braces', () {
      const content = "Text('{json}')";
      final message = ArbMessage.fromSite(_siteOf(content, "'{json}'"));

      expect(message.isExpressible, isFalse);
    });
  });

  group('ArbKeys', () {
    test('reuses the key of the same message and avoids clashes', () {
      final keys = ArbKeys({'cancel': 'Cancel', 'unknownVenue': 'Other'});
      const content = "Text('Cancel') Text('Unknown Venue') Text('of')";
      ArbMessage message(String literal) =>
          ArbMessage.fromSite(_siteOf(content, literal));

      expect(keys.keyFor(message("'Cancel'")), 'cancel');
      expect(keys.keyFor(message("'Unknown Venue'")), 'unknownVenue2');
      expect(keys.keyFor(message("'of'")), 'ofText');
      expect(keys.added.keys, ['unknownVenue2', 'ofText']);
    });
  });

  group('StringLocalizer.rewriteSource', () {
    test('replaces the string, drops const and adds the import', () {
      const content = '''
import 'package:flutter/material.dart';

Widget build(BuildContext context) => const Center(child: Text('Hi there'));
''';
      final rewrite = StringLocalizer.rewriteSource(
        content,
        [
          _string(
            _siteOf(
              content,
              "'Hi there'",
              constKeywordOffsets: [content.indexOf('const')],
            ),
          ),
        ],
        config: const L10nConfig(),
        keys: ArbKeys({}),
        importUri: 'package:app/l10n/app_localizations.dart',
      );

      expect(rewrite.localized, 1);
      expect(rewrite.content, '''
import 'package:app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

Widget build(BuildContext context) => Center(child: Text(AppLocalizations.of(context)!.hiThere));
''');
    });

    test('leaves strings whose file changed since the analysis', () {
      const analyzed = "Text('Hi there')";
      final site = _siteOf(analyzed, "'Hi there'");
      final rewrite = StringLocalizer.rewriteSource(
        'Text(other)',
        [_string(site)],
        config: const L10nConfig(),
        keys: ArbKeys({}),
        importUri: 'package:app/l10n/app_localizations.dart',
      );

      expect(rewrite.localized, 0);
      expect(rewrite.changed, 1);
      expect(rewrite.content, 'Text(other)');
    });
  });

  group('L10nConfig', () {
    test('splits the template ARB name into prefix and locale', () {
      expect(const L10nConfig().templateParts, (prefix: 'app_', locale: 'en'));
      expect(
        const L10nConfig(templateArbFile: 'intl_pt_BR.arb').templateParts,
        (prefix: 'intl_', locale: 'pt_BR'),
      );
      expect(const L10nConfig(templateArbFile: 'my_app_en.arb').templateParts, (
        prefix: 'my_app_',
        locale: 'en',
      ));
      expect(
        const L10nConfig(templateArbFile: 'strings.arb').templateParts,
        isNull,
      );
    });

    test('imports from the ARB folder and looks up with !', () {
      const config = L10nConfig();

      expect(
        config.importUri('my_app'),
        'package:my_app/l10n/app_localizations.dart',
      );
      expect(config.lookup('ctx'), 'AppLocalizations.of(ctx)!');
      expect(
        const L10nConfig(nullableGetter: false).lookup('ctx'),
        'AppLocalizations.of(ctx)',
      );
    });
  });

  group('StringLocalizer on a project', () {
    late Directory project;
    late String homePath;
    late _CountingGenerator generator;

    String fileAt(String relative) => p.join(project.path, relative);

    void write(String relative, String content) => File(fileAt(relative))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);

    StringLocalizer localizer({bool isOpen = true}) => StringLocalizer(
      diskConfig,
      generator,
      () => isOpen ? FakeSourceWriter(const FakeCodeFormatter()) : null,
      arb: diskArb,
    );

    Future<fcheck.ProjectMetrics> analyze() =>
        const CodeReview().analyze(project.path);

    Map<String, dynamic> template() =>
        jsonDecode(File(fileAt('lib/l10n/app_en.arb')).readAsStringSync())
            as Map<String, dynamic>;

    setUp(() {
      project = Directory.systemTemp.createTempSync('fide_localizer_');
      homePath = fileAt('lib/home.dart');
      generator = _CountingGenerator();
      write(
        'pubspec.yaml',
        'name: sample\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      write('lib/l10n/app_en.arb', _templateArb);
      write('lib/home.dart', _home);
    });
    tearDown(() => project.deleteSync(recursive: true));

    test('plans the strings a BuildContext can look up', () async {
      final plan = await localizer().plan(project.path, await analyze());

      expect(plan.importUri, 'package:sample/l10n/app_localizations.dart');
      expect(plan.candidates.map((string) => string.message.text), [
        'Good morning',
      ]);
      expect(
        {
          for (final MapEntry(:key, :value) in plan.rejected.entries)
            key.message.text: value,
        },
        {
          'Use {braces} here': StringLocalizer.braces,
          'Outside any build': StringLocalizer.noContext,
        },
      );
    });

    test('plan asks to set up localization without a template', () async {
      File(fileAt('lib/l10n/app_en.arb')).deleteSync();

      await expectLater(
        localizer().plan(project.path, await analyze()),
        throwsA(
          isA<Exception>().having(
            (e) => '$e',
            'message',
            allOf(contains('lib/l10n/app_en.arb'), contains('set up')),
          ),
        ),
      );
    });

    test('plan asks to migrate translations written in Dart first', () async {
      write('lib/l10n/app_localizations.dart', '''
abstract class AppLocalizations {
  String get onlyInDart;
}
''');

      await expectLater(
        localizer().plan(project.path, await analyze()),
        throwsA(
          isA<Exception>().having(
            (e) => '$e',
            'message',
            contains('migrate them to ARB first'),
          ),
        ),
      );
    });

    test('apply replaces the picked string and adds its key', () async {
      final plan = await localizer().plan(project.path, await analyze());

      final rewrite = await localizer().apply(plan, plan.candidates);

      expect(rewrite.action, AppStrings.localized);
      expect(rewrite.rewritten, 1);
      expect(rewrite.changedFiles, [homePath]);
      expect(generator.runs, 1);
      expect(template()['goodMorning'], 'Good morning');
      final content = File(homePath).readAsStringSync();
      expect(
        content,
        contains("import 'package:sample/l10n/app_localizations.dart';"),
      );
      expect(
        content,
        contains('Text(AppLocalizations.of(context)!.goodMorning)'),
      );
      expect(content, isNot(contains('const Column')));
    });

    test('apply reuses a key the template holds, generating nothing', () async {
      write('lib/l10n/app_en.arb', '{"greeting": "Good morning"}\n');
      final plan = await localizer().plan(project.path, await analyze());

      final rewrite = await localizer().apply(plan, plan.candidates);

      expect(rewrite.rewritten, 1);
      expect(generator.runs, 0);
      expect(
        File(homePath).readAsStringSync(),
        contains('AppLocalizations.of(context)!.greeting'),
      );
    });

    test('apply leaves files changed since the plan and counts them', () async {
      final plan = await localizer().plan(project.path, await analyze());
      write('lib/home.dart', '// Rewritten since.\n');

      final rewrite = await localizer().apply(plan, plan.candidates);

      expect(rewrite.rewritten, 0);
      expect(rewrite.changedFiles, isEmpty);
      expect(rewrite.skipped[HardcodedStringFinder.changedFile], 1);
      expect(template(), jsonDecode(_templateArb));
    });

    test('apply counts the strings left unchecked', () async {
      final plan = await localizer().plan(project.path, await analyze());

      final rewrite = await localizer().apply(plan, const []);

      expect(rewrite.rewritten, 0);
      expect(rewrite.skipped[HardcodedStringFinder.unchecked], 1);
    });

    test('apply needs an open project', () async {
      final plan = await localizer().plan(project.path, await analyze());

      await expectLater(
        localizer(isOpen: false).apply(plan, plan.candidates),
        throwsA(isA<StateError>()),
      );
    });
  });
}
