import 'dart:async';
import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/project_command.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_command_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_process_runner.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_command_');
  late File lock;

  setUp(() {
    lock = File(p.join(project().path, 'pubspec.lock'))
      ..writeAsStringSync('google_sign_in_ios: 6.3.6');
    File(p.join(project().path, 'pubspec.yaml')).writeAsStringSync('name: a');
  });

  /// Runs [line] in the project root with [runner].
  Future<ProjectCommandOutcome> run(
    ProcessRunner runner,
    String line, {
    Future<void>? stop,
  }) => ProjectCommandService(runner, diskWalker).run(
    ProjectCommand.parse(line),
    projectPath: project().path,
    directory: project().path,
    stop: stop,
  );

  test('tells how the command went and the files it changed', () async {
    final runner = ScriptedProcessRunner(
      result: ProcessResult(
        0,
        0,
        '> google_sign_in_ios 6.4.0 (was 6.3.6)\nChanged 1 dependency!',
        '',
      ),
      onRun: (_) => lock
        ..writeAsStringSync('google_sign_in_ios: 6.4.0')
        ..setLastModifiedSync(DateTime(2030)),
    );
    final stop = Completer<void>().future;

    final outcome = await run(
      runner,
      'flutter pub upgrade google_sign_in_ios',
      stop: stop,
    );

    expect(runner.ran.single, (
      'flutter pub upgrade google_sign_in_ios',
      project().path,
    ));
    expect(runner.stops.single, same(stop));
    expect(outcome.changedFiles, [lock.path]);
    expect(
      outcome.summary,
      'flutter pub upgrade google_sign_in_ios succeeded.\n'
      'Changed: pubspec.lock.\n'
      'Output:\n'
      '> google_sign_in_ios 6.4.0 (was 6.3.6)\nChanged 1 dependency!',
    );
  });

  test('a failure keeps the end of its output, where the error is', () async {
    final noise =
        'Resolving dependencies...\n' * AppMetric.aiCommandOutputChars;
    final runner = ScriptedProcessRunner(
      result: ProcessResult(0, 1, noise, 'version solving failed.'),
    );

    final outcome = await run(runner, 'flutter pub get');

    expect(
      outcome.summary,
      startsWith(
        'flutter pub get failed with exit code 1.\n'
        'No project file changed.\nOutput:\n…',
      ),
    );
    expect(outcome.summary, endsWith('version solving failed.'));
    expect(outcome.changedFiles, isEmpty);
  });

  test(
    'runs dart as resolved, so pub uses the SDK the project builds with',
    () async {
      final runner = ScriptedProcessRunner();

      await ProjectCommandService(
        runner,
        diskWalker,
        () async => '/sdk/bin/dart',
      ).run(
        ProjectCommand.parse('dart pub get'),
        projectPath: project().path,
        directory: project().path,
      );

      expect(runner.ran.single.$1, '/sdk/bin/dart pub get');
    },
  );

  test('a command that cannot start says so', () async {
    final runner = ScriptedProcessRunner(
      error: const ProcessException('pod', ['install'], 'No such file'),
    );

    final outcome = await run(runner, 'pod install');

    expect(outcome.summary, 'Failed to run pod install: No such file');
    expect(outcome.changedFiles, isEmpty);
  });
}
