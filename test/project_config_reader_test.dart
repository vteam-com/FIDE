import 'dart:io';

import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

void main() {
  const reader = ProjectConfigReader();
  final project = useTempDir('fide_config_');

  void write(String name, String content) =>
      File(p.join(project().path, name)).writeAsStringSync(content);

  test('platforms lists only platforms with a project folder', () {
    Directory(p.join(project().path, 'android')).createSync();
    Directory(p.join(project().path, 'web')).createSync();

    expect(reader.platforms(project().path), {
      FlutterPlatform.android,
      FlutterPlatform.web,
    });
  });

  test('pubspec and packageName are null without a pubspec', () async {
    expect(await reader.pubspec(project().path), isNull);
    expect(await reader.packageName(project().path), isNull);
  });

  test('pubspec parses the project pubspec', () async {
    write('pubspec.yaml', 'name: demo\nflutter:\n  generate: true\n');

    final pubspec = await reader.pubspec(project().path);

    expect(pubspec?.name, 'demo');
    expect(pubspec?.generatesLocalizations, isTrue);
    expect(await reader.packageName(project().path), 'demo');
  });

  test('l10nConfig is the default without an l10n.yaml', () async {
    final config = await reader.l10nConfig(project().path);

    expect(config.arbDir, 'lib/l10n');
    expect(config.outputClass, 'AppLocalizations');
  });

  test('l10nConfig reads the l10n.yaml settings', () async {
    write('l10n.yaml', 'arb-dir: lib/i18n\noutput-class: Strings\n');

    final config = await reader.l10nConfig(project().path);

    expect(config.arbDir, 'lib/i18n');
    expect(config.outputClass, 'Strings');
    expect(config.templateArbFile, 'app_en.arb');
  });

  test('l10nConfig is the default for an invalid l10n.yaml', () async {
    write('l10n.yaml', 'arb-dir: [unclosed');

    expect((await reader.l10nConfig(project().path)).arbDir, 'lib/l10n');
  });

  test('requirePackageName throws without a name in the pubspec', () async {
    await expectLater(
      reader.requirePackageName(project().path),
      throwsA(isA<Exception>()),
    );

    write('pubspec.yaml', 'name: demo\n');
    expect(await reader.requirePackageName(project().path), 'demo');
  });

  test('pubspecIn reads the pubspec at once; null without one', () {
    expect(ProjectConfigReader.pubspecIn(project().path), isNull);

    write('pubspec.yaml', 'name: demo\n');

    expect(ProjectConfigReader.pubspecIn(project().path)?.name, 'demo');
  });

  test('readOrNullSync is null for a file it can\'t read', () {
    write('a.txt', 'text');

    expect(
      ProjectConfigReader.readOrNullSync(p.join(project().path, 'a.txt')),
      'text',
    );
    expect(
      ProjectConfigReader.readOrNullSync(p.join(project().path, 'gone.txt')),
      isNull,
    );
  });

  test('packageConfigIn is null before pub get wrote the config', () {
    expect(ProjectConfigReader.packageConfigIn(project().path), isNull);

    Directory(p.join(project().path, '.dart_tool')).createSync();
    write(
      '.dart_tool/package_config.json',
      '{"packages": [{"name": "a", "rootUri": "../a/"}]}',
    );

    expect(
      ProjectConfigReader.packageConfigIn(project().path)?.libFolders['a'],
      p.join(project().path, 'a', 'lib'),
    );
  });
}
