import 'dart:convert';
import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/localization_plan.dart';
import 'package:fide/models/lookup_field.dart';
import 'package:fide/models/lookup_plan.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/lookup_field_resolver.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/string_localizer.dart';
import 'package:fide/services/string_lookup_passer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_code_formatter.dart';
import 'fake_source_writer.dart';

/// The import of the generated localizations class.
const String _importUri = 'package:sample/l10n/app_localizations.dart';

/// Why the fake resolver finds no field.
const String _noField = 'fills no String field';

/// A widget whose `String` field a caller without a context fills.
const String _header = '''
import 'package:flutter/widgets.dart';

class Header extends StatelessWidget {
  const Header({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(title);
}

final header = Header(title: 'Welcome home');

const headerKey = 'header';

const greeting = 'Hello {name}';
''';

/// The string literal [_header] passes to the field.
const String _welcome = "'Welcome home'";

/// Answers each site with [answers]' entry for its offset, or throws
/// [failure]; the sites asked kept in [asked].
class _FakeResolver implements LookupFieldResolver {
  _FakeResolver({this.answers = const {}, this.failure});

  final Map<int, LookupSiteField> answers;

  final Exception? failure;

  /// Every request's sites.
  final List<List<LookupSite>> asked = [];

  @override
  Future<LookupField> lookupField({
    required String filePath,
    required int offset,
  }) => throw UnimplementedError();

  @override
  Future<List<LookupSiteField>> lookupFields(List<LookupSite> sites) async {
    asked.add(sites);
    if (failure case final failure?) throw failure;
    return [
      for (final site in sites)
        answers[site.offset] ?? (field: null, error: _noField),
    ];
  }
}

/// `flutter gen-l10n` doing nothing, counting its runs.
class _CountingGenerator extends L10nGenerator {
  _CountingGenerator() : super(const ProcessRunner(), arb: diskArb);

  /// How many times the classes were generated.
  int runs = 0;

  @override
  Future<void> generateClasses(String projectPath) async => runs++;
}

void main() {
  late Directory project;
  late String headerPath;

  /// The string [literal] of [_header], with [role] and [contextName].
  HardcodedString stringOf(
    String literal, {
    fcheck.HardcodedStringRole role = fcheck.HardcodedStringRole.presentation,
    String? contextName,
  }) => HardcodedString(
    path: headerPath,
    line: 1,
    site: fcheck.HardcodedStringSite(
      offset: _header.indexOf(literal),
      length: literal.length,
      textParts: [literal.substring(1, literal.length - 1)],
      interpolations: const [],
      isWidgetOutput: true,
      buildContextName: contextName,
      role: role,
    ),
  );

  /// The `Header.title` field [_header] declares, filled with [_welcome]
  /// and read in `build`.
  LookupField titleField() {
    const read = 'Text(title)';
    final readOffset = _header.indexOf(read) + 'Text('.length;
    return LookupField(
      className: 'Header',
      name: 'title',
      path: headerPath,
      typeOffset: _header.indexOf('String title'),
      typeLength: 'String'.length,
      arguments: [
        (
          path: headerPath,
          offset: _header.indexOf(_welcome),
          length: _welcome.length,
          source: _welcome,
        ),
      ],
      reads: [
        (
          path: headerPath,
          offset: readOffset,
          end: readOffset + 'title'.length,
          contextName: 'context',
        ),
      ],
    );
  }

  LocalizationPlan planOf(Map<HardcodedString, String> rejected) =>
      LocalizationPlan(
        projectPath: project.path,
        config: const L10nConfig(),
        importUri: _importUri,
        candidates: const [],
        rejected: rejected,
        skipped: const {},
      );

  StringLookupPasser passerWith(
    LookupFieldResolver resolver, [
    L10nGenerator? generator,
  ]) => StringLookupPasser(
    resolver,
    FakeSourceWriter(const FakeCodeFormatter()),
    generator ?? _CountingGenerator(),
    diskArb,
  );

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_lookup_passer_');
    headerPath = p.join(project.path, 'lib', 'header.dart');
    File(p.join(project.path, 'pubspec.yaml'))
        .writeAsStringSync('name: sample\n');
    File(headerPath)
      ..createSync(recursive: true)
      ..writeAsStringSync(_header);
    File(p.join(project.path, 'lib', 'l10n', 'app_en.arb'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{"@@locale": "en"}\n');
  });
  tearDown(() => project.deleteSync(recursive: true));

  group('plan', () {
    test('asks only for text shown without a BuildContext', () async {
      final shown = stringOf(_welcome);
      final resolver = _FakeResolver(
        answers: {shown.site.offset: (field: titleField(), error: null)},
      );

      final plan = await passerWith(resolver).plan(
        planOf({
          shown: StringLocalizer.noContext,
          stringOf("'Hello {name}'"): StringLocalizer.braces,
          stringOf("'header'", role: fcheck.HardcodedStringRole.data):
              StringLocalizer.noContext,
          stringOf(
            "'package:flutter/widgets.dart'",
            role: fcheck.HardcodedStringRole.fragment,
          ): StringLocalizer.noContext,
        }),
      );

      expect(resolver.asked, [
        [(filePath: headerPath, offset: shown.site.offset)],
      ]);
      expect(plan.candidates.keys, [shown]);
      expect(plan.candidates[shown]!.id, 'Header.title');
      expect(plan.rejected, isEmpty);
    });

    test('asks nothing when no string lacks a BuildContext', () async {
      final resolver = _FakeResolver();

      final plan = await passerWith(resolver)
          .plan(planOf({stringOf(_welcome): StringLocalizer.braces}));

      expect(resolver.asked, isEmpty);
      expect(plan.candidates, isEmpty);
      expect(plan.rejected, isEmpty);
    });

    test('says why a string fills no field', () async {
      final shown = stringOf(_welcome);

      final plan = await passerWith(_FakeResolver())
          .plan(planOf({shown: StringLocalizer.noContext}));

      expect(plan.candidates, isEmpty);
      expect(plan.rejected[shown], contains(_noField));
      expect(plan.rejected[shown], isNot(contains('Exception')));
    });

    test('rejects every string with the reason the analysis failed', () async {
      final shown = stringOf(_welcome);
      final other = stringOf("'Hello {name}'");

      final plan =
          await passerWith(
            _FakeResolver(failure: Exception('analysis stopped')),
          ).plan(
            planOf({
              shown: StringLocalizer.noContext,
              other: StringLocalizer.noContext,
            }),
          );

      expect(plan.candidates, isEmpty);
      expect(plan.rejected.keys, unorderedEquals([shown, other]));
      expect(plan.rejected.values.toSet(), {contains('analysis stopped')});
    });
  });

  test('apply turns the field into a lookup and adds its key', () async {
    final shown = stringOf(_welcome);
    final generator = _CountingGenerator();

    final rewrite = await passerWith(_FakeResolver(), generator).apply(
      planOf({shown: StringLocalizer.noContext}),
      LookupPlan(candidates: {shown: titleField()}),
      [shown],
    );

    expect(rewrite.action, AppStrings.localized);
    expect(rewrite.rewritten, 1);
    expect(rewrite.changedFiles, [headerPath]);
    expect(rewrite.skipped, isEmpty);
    expect(generator.runs, 1);

    final content = File(headerPath).readAsStringSync();
    expect(content, contains("import '$_importUri';"));
    expect(
      content,
      contains('final String Function(AppLocalizations l10n) title;'),
    );
    expect(content, contains('Text(title(AppLocalizations.of(context)!))'));
    expect(content, contains('title: (l10n) => l10n.welcomeHome'));

    final arb = jsonDecode(
      File(p.join(project.path, 'lib', 'l10n', 'app_en.arb'))
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(arb['welcomeHome'], 'Welcome home');
  });
}
