import 'dart:convert';
import 'dart:io';

import 'package:fide/models/dependency_version.dart';
import 'package:fide/models/project_metrics.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/health_checker.dart';
import 'package:fide/services/project_analyzer.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/pubspec_upgrader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'disk_services.dart';
import 'fake_process_runner.dart';
import 'test_files.dart';

const String _pubspec = '''
name: demo
version: 1.2.3
description: Demo app
dependencies:
  flutter:
    sdk: flutter
  http: ^1.0.0
dev_dependencies:
  lints: ^2.0.0
''';

// Keeps pubspec.yaml in memory, recording each text written to it
class _MemoryPubspecReader extends ProjectConfigReader {
  String yaml = _pubspec;
  final List<String> writes = [];

  @override
  Future<bool> updateFile(
    String path,
    String Function(String text) change,
  ) async {
    final changed = change(yaml);
    if (changed != yaml) writes.add(yaml = changed);
    return true;
  }
}

/// Fails every command, as pub does offline.
ScriptedProcessRunner _offlineRunner() =>
    ScriptedProcessRunner(exitCode: 1, stderr: 'offline');

void main() {
  final project = useTempDir('fide_maint_');

  setUp(() {
    File('${project().path}/pubspec.yaml').writeAsStringSync(_pubspec);
    Directory('${project().path}/lib').createSync();
    File('${project().path}/lib/main.dart').writeAsStringSync('void main() {}');
  });

  group('ProjectAnalyzer.analyze', () {
    test('reads pubspec info and dependencies', () async {
      final metrics = await const ProjectAnalyzer(
        ProjectConfigReader(),
        diskWalker,
      ).analyze(project().path);

      expect(metrics.name, 'demo');
      expect(metrics.version, '1.2.3');
      expect(metrics.dependencies, {
        'flutter': DependencyVersion.sdk,
        'http': const DependencyVersion.hosted('^1.0.0'),
      });
      expect(metrics.devDependencies, {
        'lints': const DependencyVersion.hosted('^2.0.0'),
      });
    });

    test('counts files and tracked directories in one walk', () async {
      final metrics = await const ProjectAnalyzer(
        ProjectConfigReader(),
        diskWalker,
      ).analyze(project().path);

      expect(metrics.fileStats, {'yaml': 1, 'dart': 1});
      expect(metrics.totalFiles, 2);
      expect(metrics.directoryStructure, {'lib': 1});
    });

    test('HealthChecker reports a missing lock and lint rules', () async {
      const checker = HealthChecker(diskWalker, GitRunner(ProcessRunner()));
      final health = await checker.check(project().path);

      expect(health.hasPubspecLock, false);
      expect(health.largeFiles, isEmpty);
      expect(health.issues(project().path).map((issue) => issue.label), [
        'Missing pubspec.lock',
        'No lint rules',
      ]);

      File('${project().path}/analysis_options.yaml')
          .writeAsStringSync('include: package:lints/recommended.yaml\n');
      expect((await checker.check(project().path)).hasLintRules, isTrue);
    });
  });

  test('outdated reads pub\'s JSON of every package', () async {
    final runner = ScriptedProcessRunner(
      results: {
        'flutter pub outdated --json --show-all': ProcessResult(
          0,
          0,
          jsonEncode({
            'packages': [
              {
                'package': 'http',
                'kind': 'direct',
                'isDiscontinued': false,
                'isCurrentAffectedByAdvisory': true,
                'current': {'version': '1.0.0'},
                'upgradable': {'version': '1.1.0'},
                'resolvable': {'version': '1.1.0'},
                'latest': {'version': '2.0.0'},
              },
            ],
          }),
          '',
        ),
      },
    );

    final report = await ProjectMaintenanceService(
      runner,
      config: diskConfig,
    ).outdated(project().path);

    final http = report.packages.single;
    expect((http.upgradable, http.latest), ('1.1.0', '2.0.0'));
    expect(http.warnings, ['A security advisory affects http 1.0.0']);
    expect(
      ProjectMaintenanceService(
        ScriptedProcessRunner(
          results: {
            'flutter pub outdated --json --show-all': ProcessResult(
              0,
              1,
              '',
              'offline',
            ),
          },
        ),
        config: diskConfig,
      ).outdated(project().path),
      throwsA(
        isA<MaintenanceException>().having(
          (e) => '$e',
          'message',
          contains('offline'),
        ),
      ),
    );
  });

  test('ProjectMetrics survives the JSON cache round trip', () async {
    final metrics = await const ProjectAnalyzer(
      ProjectConfigReader(),
      diskWalker,
    ).analyze(project().path);

    final restored = ProjectMetrics.fromJson(
      jsonDecode(jsonEncode(metrics.toJson())) as Map<String, dynamic>,
    );

    expect(restored.toJson(), metrics.toJson());
    expect(restored.dependencies, metrics.dependencies);
  });

  test('VersionConflictException summarizes pub and names the package', () {
    const error = '''
Resolving dependencies...
Because demo depends on both http ^0.13.0 and web ^1.0.0, version solving failed.

Because demo depends on both http ^0.13.0 and foo any, version solving failed.
* Consider downgrading your constraint on http
''';

    final conflict = VersionConflictException.fromPubError(error);

    expect(conflict.package, 'http');
    expect(conflict.summary, startsWith('Because demo depends on both http'));
    expect(VersionConflictException.isConflict(error), isTrue);
    // Pub reasons before the failure, then advises: the reasoning alone
    expect(
      VersionConflictException.fromPubError('''
Resolving dependencies...
Because desktop_drop >=0.9.0 depends on cross_file ^0.4.0 and file_picker 13.6.3 depends on cross_file ^0.3.5+4, desktop_drop >=0.9.0 is incompatible with file_picker 13.6.3.
So, because money depends on both file_picker 13.6.3 and desktop_drop 0.9.2, version solving failed.


You can try the following suggestion to make the pubspec resolve:
* Consider downgrading your constraint on file_picker: flutter pub add file_picker:^7.0.2
''').summary,
      'Because desktop_drop >=0.9.0 depends on cross_file ^0.4.0 and '
      'file_picker 13.6.3 depends on cross_file ^0.3.5+4, desktop_drop '
      '>=0.9.0 is incompatible with file_picker 13.6.3. So, because money '
      'depends on both file_picker 13.6.3 and desktop_drop 0.9.2, version '
      'solving failed.',
    );
    expect(
      VersionConflictException.fromPubError('boom').summary,
      'Dependency conflict detected',
    );
    expect('${const MaintenanceException('oops')}', 'oops');
  });

  group('PubOutdated.parse', () {
    test('reads the packages and which can be upgraded', () {
      final outdated = PubOutdated.parse(
        jsonEncode({
          'packages': [
            {
              'package': 'http',
              'kind': 'direct',
              'current': {'version': '1.0.0'},
              'resolvable': {'version': '1.1.0'},
            },
            {
              'package': 'lints',
              'kind': 'dev',
              'current': {'version': '2.0.0'},
              'resolvable': {'version': '2.0.0'},
            },
            {
              'package': 'meta',
              'kind': 'transitive',
              'current': {'version': '1.0.0'},
              'resolvable': {'version': '1.9.0'},
            },
            {'kind': 'direct'},
          ],
        }),
      );

      expect(outdated.packages.map((p) => p.name), ['http', 'lints', 'meta']);
      expect(outdated.upgradable.map((p) => (p.name, p.resolvable)), [
        ('http', '1.1.0'),
      ]);
      expect(outdated.packages[1].pubspecSection, 'dev_dependencies');
      expect(outdated.packages[2].isDeclared, isFalse);
    });

    test('rejects JSON of another shape', () {
      expect(() => PubOutdated.parse('[]'), throwsFormatException);
      expect(() => PubOutdated.parse('{"packages": 1}'), throwsFormatException);
    });
  });

  test('PubspecUpgrader raises declared constraints only', () {
    final upgrade = PubspecUpgrader.upgrade(_pubspec, const [
      PubOutdatedPackage(
        name: 'http',
        kind: 'direct',
        current: '1.0.0',
        resolvable: '1.1.0',
      ),
      PubOutdatedPackage(
        name: 'missing',
        kind: 'dev',
        current: '1.0.0',
        resolvable: '2.0.0',
      ),
    ]);

    expect(upgrade.upgraded.map((p) => p.name), ['http']);
    expect(upgrade.yaml, contains('http: 1.1.0'));
    expect(upgrade.yaml, contains('lints: ^2.0.0'));
  });

  group('ProjectMaintenanceService.upgradeToResolvable', () {
    test('raises outdated constraints and runs pub get', () async {
      final runner = ScriptedProcessRunner(
        results: {
          'flutter pub outdated --json --show-all': ProcessResult(
            0,
            0,
            jsonEncode({
              'packages': [
                {
                  'package': 'http',
                  'kind': 'direct',
                  'current': {'version': '1.0.0'},
                  'resolvable': {'version': '1.1.0'},
                },
                {
                  'package': 'meta',
                  'kind': 'transitive',
                  'current': {'version': '1.0.0'},
                  'resolvable': {'version': '1.9.0'},
                },
              ],
            }),
            '',
          ),
        },
      );

      final updated = await ProjectMaintenanceService(
        runner,
        config: diskConfig,
      ).upgradeToResolvable(project().path);

      expect(updated.map((p) => (p.name, p.current, p.resolvable)), [
        ('http', '1.0.0', '1.1.0'),
      ]);
      expect(
        File('${project().path}/pubspec.yaml').readAsStringSync(),
        contains('http: 1.1.0'),
      );
      expect(runner.commands.last, 'flutter pub get');
    });

    test('surfaces pub version-solving errors to the caller', () async {
      final runner = ScriptedProcessRunner(
        results: {
          'flutter pub outdated --json --show-all': ProcessResult(
            0,
            0,
            jsonEncode({
              'packages': [
                {
                  'package': 'http',
                  'kind': 'direct',
                  'current': {'version': '1.0.0'},
                  'resolvable': {'version': '1.1.0'},
                },
              ],
            }),
            '',
          ),
          'flutter pub get': ProcessResult(0, 1, '', 'version solving failed.'),
        },
      );

      expect(
        ProjectMaintenanceService(
          runner,
          config: diskConfig,
        ).upgradeToResolvable(project().path),
        throwsA(isA<VersionConflictException>()),
      );
    });

    test('runs no pub get when nothing is upgradable', () async {
      final runner = ScriptedProcessRunner();
      expect(
        await ProjectMaintenanceService(
          runner,
          config: diskConfig,
        ).upgrade(project().path, const []),
        isEmpty,
      );
      expect(runner.commands, isEmpty);
    });

    test('upgrades only the packages given', () async {
      final runner = ScriptedProcessRunner();
      final updated =
          await ProjectMaintenanceService(runner, config: diskConfig).upgrade(
            project().path,
            const [
              PubOutdatedPackage(
                name: 'lints',
                kind: PubOutdatedPackage.devKind,
                current: '2.0.0',
                resolvable: '3.0.0',
              ),
            ],
          );

      expect(updated.map((p) => p.name), ['lints']);
      final yaml = File('${project().path}/pubspec.yaml').readAsStringSync();
      expect(yaml, contains('lints: 3.0.0'));
      expect(yaml, contains('http: ^1.0.0'));
      expect(runner.commands, ['flutter pub get']);
    });

    test('puts pubspec.yaml back when pub cannot resolve it', () async {
      final runner = ScriptedProcessRunner(
        results: {
          'flutter pub get': ProcessResult(0, 1, '', 'version solving failed.'),
        },
      );

      await expectLater(
        ProjectMaintenanceService(runner, config: diskConfig).upgrade(
          project().path,
          const [
            PubOutdatedPackage(
              name: 'http',
              kind: PubOutdatedPackage.directKind,
              current: '1.0.0',
              resolvable: '2.0.0',
            ),
          ],
        ),
        throwsA(isA<VersionConflictException>()),
      );
      expect(
        File('${project().path}/pubspec.yaml').readAsStringSync(),
        _pubspec,
      );
    });

    test(
      'rolls the pubspec back through its reader when pub get fails',
      () async {
        final runner = ScriptedProcessRunner(
          results: {
            'flutter pub get': ProcessResult(0, 1, '', 'network unreachable'),
          },
        );
        final config = _MemoryPubspecReader();

        await expectLater(
          ProjectMaintenanceService(runner, config: config).upgrade(
            '/demo',
            const [
              PubOutdatedPackage(
                name: 'http',
                kind: PubOutdatedPackage.directKind,
                current: '1.0.0',
                resolvable: '2.0.0',
              ),
            ],
          ),
          throwsA(isA<MaintenanceException>()),
        );
        expect(config.writes, hasLength(2));
        expect(config.writes.first, contains('http: 2.0.0'));
        expect(config.yaml, _pubspec);
      },
    );
  });

  group('ProjectMaintenanceService.removeDependencies', () {
    setUp(
      () => File('${project().path}/pubspec.yaml').writeAsStringSync(_pubspec),
    );

    test('removes the packages, then gets the others', () async {
      final runner = ScriptedProcessRunner();

      final removed = await ProjectMaintenanceService(
        runner,
        config: ProjectConfigReader(),
      ).removeDependencies(project().path, ['http', 'lints']);

      expect(removed, ['http', 'lints']);
      final yaml = File('${project().path}/pubspec.yaml').readAsStringSync();
      expect(yaml, isNot(contains('http')));
      expect(yaml, isNot(contains('lints')));
      expect(runner.commands.single, endsWith('pub get'));
    });

    test('puts pubspec.yaml back when pub fails', () async {
      await expectLater(
        ProjectMaintenanceService(
          _offlineRunner(),
          config: ProjectConfigReader(),
        ).removeDependencies(project().path, ['http']),
        throwsA(isA<MaintenanceException>()),
      );
      expect(
        File('${project().path}/pubspec.yaml').readAsStringSync(),
        _pubspec,
      );
    });
  });

  group('ProjectMaintenanceService.raiseSdkConstraints', () {
    const lock = '''
sdks:
  dart: ">=3.13.0 <4.0.0"
''';

    setUp(() {
      File('${project().path}/pubspec.yaml').writeAsStringSync(
        "name: demo\npublish_to: 'none'\nenvironment:\n  sdk: ^3.4.0\n",
      );
      File('${project().path}/pubspec.lock').writeAsStringSync(lock);
    });

    test('raises the bound to the lock\'s, then gets the packages', () async {
      final runner = ScriptedProcessRunner();

      final raised = await ProjectMaintenanceService(
        runner,
        config: ProjectConfigReader(),
      ).raiseSdkConstraints(project().path);

      expect(raised.map((gap) => '${gap.needed}'), ['3.13.0']);
      expect(
        File('${project().path}/pubspec.yaml').readAsStringSync(),
        contains('sdk: ^3.13.0'),
      );
      expect(runner.commands.single, endsWith('pub get'));
    });

    test('puts pubspec.yaml back when pub fails', () async {
      final runner = _offlineRunner();

      await expectLater(
        ProjectMaintenanceService(
          runner,
          config: ProjectConfigReader(),
        ).raiseSdkConstraints(project().path),
        throwsA(isA<MaintenanceException>()),
      );
      expect(
        File('${project().path}/pubspec.yaml').readAsStringSync(),
        contains('sdk: ^3.4.0'),
      );
    });
  });

  group('ProjectMaintenanceService.addLintRules', () {
    const flutterApp =
        'name: demo\ndependencies:\n  flutter:\n    sdk: flutter\n';
    String options() =>
        File('${project().path}/analysis_options.yaml').readAsStringSync();

    test('adds flutter_lints, then writes the include', () async {
      File('${project().path}/pubspec.yaml').writeAsStringSync(flutterApp);
      final runner = ScriptedProcessRunner();

      final added = await ProjectMaintenanceService(
        runner,
        config: ProjectConfigReader(),
      ).addLintRules(project().path);

      expect(added, 'flutter_lints');
      expect(runner.commands.single, endsWith('pub add --dev flutter_lints'));
      expect(options(), 'include: package:flutter_lints/flutter.yaml\n');
    });

    test('only includes the rules of a package declared already', () async {
      File(
        '${project().path}/pubspec.yaml',
      ).writeAsStringSync('name: tool\ndev_dependencies:\n  lints: ^6.0.0\n');
      File('${project().path}/analysis_options.yaml')
          .writeAsStringSync('analyzer:\n  exclude:\n    - build/**\n');
      final runner = ScriptedProcessRunner();

      await ProjectMaintenanceService(
        runner,
        config: ProjectConfigReader(),
      ).addLintRules(project().path);

      expect(runner.commands, isEmpty);
      expect(
        options(),
        'include: package:lints/recommended.yaml\n\n'
        'analyzer:\n  exclude:\n    - build/**\n',
      );
    });

    test('changes nothing when the project lints already', () async {
      const linting = 'include: package:lints/recommended.yaml\n';
      File('${project().path}/analysis_options.yaml')
          .writeAsStringSync(linting);
      final runner = ScriptedProcessRunner();

      final added = await ProjectMaintenanceService(
        runner,
        config: ProjectConfigReader(),
      ).addLintRules(project().path);

      expect(added, isNull);
      expect(runner.commands, isEmpty);
      expect(options(), linting);
    });

    test('writes no options when pub fails', () async {
      File('${project().path}/pubspec.yaml').writeAsStringSync(flutterApp);

      await expectLater(
        ProjectMaintenanceService(
          _offlineRunner(),
          config: ProjectConfigReader(),
        ).addLintRules(project().path),
        throwsA(isA<MaintenanceException>()),
      );
      expect(
        File('${project().path}/analysis_options.yaml').existsSync(),
        isFalse,
      );
    });
  });
}
