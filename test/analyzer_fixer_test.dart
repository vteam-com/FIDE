import 'dart:io';

import 'package:fide/services/analyzer_fixer.dart';
import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/file_snapshot.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/pubspec_upgrader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_code_formatter.dart';
import 'fake_dart_analyzer.dart';
import 'fake_process_runner.dart';
import 'test_files.dart';

/// The Dart tool the fixer is given.
const String _dart = '/sdk/bin/dart';

/// The library `dart fix` moves imports away from.
const String _old = "import 'package:flutter/material.dart';";

/// The library it moves them to.
const String _new = "import 'package:material_ui/material_ui.dart';";

/// The pubspec before the fix.
const String _pubspec = 'name: demo\ndependencies:\n  intl: ^0.20.2\n';

/// What `dart analyze` prints of the deprecated imports.
const String _deprecated =
    "   info - lib/a.dart:1:1 - 'package:flutter/material.dart' is "
    "deprecated and shouldn't be used. - deprecated_member_use\n"
    "   info - lib/b.dart:2:1 - 'package:flutter/material.dart' is "
    "deprecated and shouldn't be used. - deprecated_member_use\n";

/// What `dart analyze` prints of an error the fix would add.
const String _addedError =
    "  error - lib/a.dart:3:5 - Undefined name 'Colors'. - "
    'undefined_identifier\n';

/// What a clean `dart analyze` prints.
const String _clean = 'No issues found!';

/// The dry run proposing the deprecated import's fix.
const String _dryRun = 'lib/a.dart\n  deprecated_member_use - 1 fix\n';

void main() {
  final folder = useTempDir('analyzer_fixer_');
  late String project;

  String read(String path) => File(p.join(project, path)).readAsStringSync();

  setUp(() {
    project = folder().path;
    writeFile(p.join(project, 'pubspec.yaml'), _pubspec);
    writeFile(p.join(project, 'lib', 'a.dart'), '$_old\n');
    // dart fix skips a file ignoring the deprecation
    writeFile(
      p.join(project, 'lib', 'b.dart'),
      '// ignore_for_file: deprecated_member_use\n$_old\n',
    );
  });

  /// A runner whose `dart fix --apply` moves a.dart's import and adds
  /// material_ui with `any`, as Flutter's fix data does, and whose
  /// `pub add` pins it.
  ScriptedProcessRunner runner() => ScriptedProcessRunner(
    results: {
      '$_dart fix --dry-run': processResult(stdout: _dryRun),
      '$_dart fix --apply --code=deprecated_member_use': processResult(
        stdout: 'lib/a.dart\n',
      ),
    },
    onRun: (command) {
      final line = command.join(' ');
      // Only while there is something left to fix, as dart fix does
      if (line == '$_dart fix --apply --code=deprecated_member_use' &&
          read('lib/a.dart') == '$_old\n') {
        writeFile(p.join(project, 'lib', 'a.dart'), '$_new\n');
        writeFile(
          p.join(project, 'pubspec.yaml'),
          '$_pubspec  material_ui: ${PubspecUpgrader.anyVersion}\n',
        );
      } else if (line.endsWith('pub add material_ui')) {
        writeFile(
          p.join(project, 'pubspec.yaml'),
          '$_pubspec  material_ui: ^1.14.0\n',
        );
      }
    },
  );

  AnalyzerFixer fixer(ProcessRunner runner, FakeDartAnalyzer analyzer) =>
      AnalyzerFixer(
        fixer: DartFixer(runner, const FakeCodeFormatter(), () async => _dart),
        analyzer: analyzer,
        maintenance: ProjectMaintenanceService(
          runner,
          config: const ProjectConfigReader(),
        ),
        resolved: () => null,
        walker: const ProjectFileWalker(),
        formatter: const FakeCodeFormatter(),
      );

  test(
    'completes the migration dart fix starts, and pins its package',
    () async {
      final runs = runner();
      final analyzer = FakeDartAnalyzer(
        (run) => run == 0 ? _deprecated : _clean,
      );

      final result = await fixer(
        runs,
        analyzer,
      ).fix(project, select: (fixable) => fixable);

      expect(read('lib/a.dart'), '$_new\n');
      expect(
        read('lib/b.dart'),
        '// ignore_for_file: deprecated_member_use\n$_new\n',
      );
      expect(read('pubspec.yaml'), '$_pubspec  material_ui: ^1.14.0\n');
      expect(runs.commands, contains(endsWith('pub add material_ui')));
      expect(result.before.diagnostics, hasLength(2));
      expect(result.after.diagnostics, isEmpty);
      expect(
        result.changedFiles.map((path) => p.relative(path, from: project)),
        unorderedEquals(['lib/a.dart', 'lib/b.dart', 'pubspec.yaml']),
      );
    },
  );

  test('puts every file back when the fix adds an error', () async {
    final runs = runner();
    final analyzer = FakeDartAnalyzer(
      (run) => run == 0 ? _deprecated : _addedError,
    );

    await expectLater(
      fixer(runs, analyzer).fix(project, select: (fixable) => fixable),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains("Undefined name 'Colors'."),
        ),
      ),
    );

    expect(read('lib/a.dart'), '$_old\n');
    expect(
      read('lib/b.dart'),
      '// ignore_for_file: deprecated_member_use\n$_old\n',
    );
    expect(read('pubspec.yaml'), _pubspec);
    expect(runs.commands.last, endsWith('pub get'));
  });

  test('changes nothing when dart fix has no code to fix', () async {
    final runs = ScriptedProcessRunner();
    final analyzer = FakeDartAnalyzer.printing(_deprecated);

    final result = await fixer(
      runs,
      analyzer,
    ).fix(project, select: (fixable) => fixable);

    expect(result.changedFiles, isEmpty);
    expect(runs.commands, ['$_dart fix --dry-run']);
  });

  group('FileSnapshot', () {
    test('lists and restores only the files changed since', () async {
      final a = p.join(project, 'lib', 'a.dart');
      final b = p.join(project, 'lib', 'b.dart');
      final snapshot = await FileSnapshot.take([a, b]);
      final untouched = File(b).lastModifiedSync();
      writeFile(a, 'changed');

      expect(await snapshot.changedPaths(), [a]);
      await snapshot.restore();

      expect(read('lib/a.dart'), '$_old\n');
      expect(File(b).lastModifiedSync(), untouched);
      expect(await snapshot.changedPaths(), isEmpty);
    });
  });

  group('PubspecUpgrader.addedUnpinned', () {
    test('lists the packages newly declared with any, dev ones prefixed', () {
      expect(
        PubspecUpgrader.addedUnpinned(
          'name: demo\ndependencies:\n  path: any\n',
          'name: demo\ndependencies:\n  path: any\n  material_ui: any\n'
              '  intl: ^0.20.2\ndev_dependencies:\n  lints: any\n',
        ),
        ['material_ui', 'dev:lints'],
      );
    });
  });
}
