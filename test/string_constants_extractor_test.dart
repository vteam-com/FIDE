import 'dart:io';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/constants_class.dart';
import 'package:fide/models/constants_plan.dart';
import 'package:fide/models/hardcoded_string.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/string_constants_extractor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('fide_constants_'));
  tearDown(() => root.deleteSync(recursive: true));

  /// The string [literal] in the file [path] holding [content].
  HardcodedString stringIn(String path, String content, String literal) =>
      HardcodedString(
        path: path,
        line: 1,
        site: fcheck.HardcodedStringSite(
          offset: content.indexOf(literal),
          length: literal.length,
          textParts: [literal.substring(1, literal.length - 1)],
          interpolations: const [],
          isWidgetOutput: false,
          calleeName: 'collection',
        ),
      );

  test('declares one constant per value, reusing existing ones', () async {
    const service = '''
final users = db.collection('users').orderBy('name');
final venues = db.collection('venues').orderBy('name');
''';
    final servicePath = p.join(root.path, 'lib', 'service.dart');
    final constantsPath = p.join(
      root.path,
      'lib',
      'constants',
      'data_keys.dart',
    );
    File(servicePath)
      ..createSync(recursive: true)
      ..writeAsStringSync(service);
    File(constantsPath)
      ..createSync(recursive: true)
      ..writeAsStringSync('''
class DataKeys {
  DataKeys._();

  static const String users = 'users';
}
''');
    final strings = [
      for (final literal in ["'users'", "'venues'"])
        stringIn(servicePath, service, literal),
      for (final match in RegExp("'name'").allMatches(service))
        HardcodedString(
          path: servicePath,
          line: 1,
          site: fcheck.HardcodedStringSite(
            offset: match.start,
            length: match.end - match.start,
            textParts: const ['name'],
            interpolations: const [],
            isWidgetOutput: false,
            calleeName: 'orderBy',
          ),
        ),
    ];
    final plan = ConstantsPlan(
      className: 'DataKeys',
      constantsPath: constantsPath,
      importUri: 'package:app/constants/data_keys.dart',
      candidates: strings,
      skipped: const {},
    );

    final result = await const StringConstantsExtractor(
      CodeFormatter(ProcessRunner()),
      ProjectConfigReader(),
    ).apply(plan, strings);

    expect(result.rewritten, 4);
    expect(File(servicePath).readAsStringSync(), '''
import 'package:app/constants/data_keys.dart';

final users = db.collection(DataKeys.users).orderBy(DataKeys.name);
final venues = db.collection(DataKeys.venues).orderBy(DataKeys.name);
''');
    final constants = File(constantsPath).readAsStringSync();
    expect(RegExp('static const String').allMatches(constants), hasLength(3));
    expect(
      constants.indexOf("name = 'name'"),
      lessThan(constants.indexOf("venues = 'venues'")),
    );
  });

  test('rewrites data ids and text into their classes in one pass', () async {
    const screen = """
final title = Text('Settings');
final users = db.collection('users');
""";
    final screenPath = p.join(root.path, 'lib', 'screen.dart');
    File(screenPath)
      ..createSync(recursive: true)
      ..writeAsStringSync(screen);
    ConstantsPlan planOf(ConstantsClass into, String literal) {
      final string = stringIn(screenPath, screen, literal);
      return ConstantsPlan(
        className: into.name,
        constantsClass: into,
        constantsPath: p.join(root.path, 'lib', into.fileInLib),
        importUri: 'package:app/${into.fileInLib}',
        candidates: [string],
        skipped: const {},
      );
    }

    final data = planOf(ConstantsClass.dataKeys, "'users'");
    final text = planOf(ConstantsClass.appStrings, "'Settings'");
    final result =
        await const StringConstantsExtractor(
          CodeFormatter(ProcessRunner()),
          ProjectConfigReader(),
        ).applyAll([
          (plan: data, selected: data.candidates),
          (plan: text, selected: text.candidates),
        ]);

    expect(result.rewritten, 2);
    final rewritten = File(screenPath).readAsStringSync();
    expect(rewritten, contains('Text(AppStrings.settings)'));
    expect(rewritten, contains('db.collection(DataKeys.users)'));
    expect(
      rewritten,
      contains("import 'package:app/constants/app_strings.dart';"),
    );
    expect(
      rewritten,
      contains("import 'package:app/constants/data_keys.dart';"),
    );
    expect(
      File(text.constantsPath).readAsStringSync(),
      contains("/// The `Settings` text.\n  static const String settings"),
    );
  });

  test('imports the constants of a part file in its library', () async {
    const library = "part 'agent.tools.dart';\n";
    const part = "part of 'agent.dart';\n\nfinal key = map['path'];\n";
    final libraryPath = p.join(root.path, 'lib', 'agent.dart');
    final partPath = p.join(root.path, 'lib', 'agent.tools.dart');
    File(libraryPath)
      ..createSync(recursive: true)
      ..writeAsStringSync(library);
    File(partPath).writeAsStringSync(part);
    final string = stringIn(partPath, part, "'path'");
    final plan = ConstantsPlan(
      className: 'DataKeys',
      constantsPath: p.join(root.path, 'lib', 'constants', 'data_keys.dart'),
      importUri: 'package:app/constants/data_keys.dart',
      candidates: [string],
      skipped: const {},
    );

    final result = await const StringConstantsExtractor(
      CodeFormatter(ProcessRunner()),
      ProjectConfigReader(),
    ).apply(plan, [string]);

    expect(result.rewritten, 1);
    expect(File(partPath).readAsStringSync(), contains('map[DataKeys.path]'));
    expect(File(partPath).readAsStringSync(), isNot(contains('import')));
    expect(
      File(libraryPath).readAsStringSync(),
      contains("import 'package:app/constants/data_keys.dart';"),
    );
  });
}
