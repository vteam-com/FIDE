import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/flutter_app_session.dart';
import 'package:fide/models/app_run_mode.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_flutter_daemon.dart';
import 'fake_process_runner.dart';

void main() {
  late List<String> output;
  late List<String> errors;
  late BuildOutput sink;

  setUp(() {
    output = [];
    errors = [];
    sink = BuildOutput(onOutput: output.add, onError: errors.add);
  });

  group('FlutterBuildService.build', () {
    test('runs flutter build once and returns its exit code', () async {
      final runner = ScriptedProcessRunner(exitCode: 1, stderr: 'failed');

      final exitCode = await FlutterBuildService(runner)
          .build('/p', FlutterPlatform.ios, sink);

      expect(exitCode, 1);
      expect(runner.commands, ['flutter build ios']);
      expect(errors, ['failed']);
    });

    test('adds the wasm dry-run opt-out for web builds', () async {
      final runner = ScriptedProcessRunner();

      await FlutterBuildService(runner).build('/p', FlutterPlatform.web, sink);

      expect(runner.commands, ['flutter build web --no-wasm-dry-run']);
    });
  });

  group('FlutterBuildService.clean', () {
    test('throws when flutter clean fails', () async {
      final runner = ScriptedProcessRunner(exitCode: 1);

      expect(
        FlutterBuildService(runner).clean('/p', sink),
        throwsA(
          isA<BuildException>()
              .having((e) => e.exitCode, 'exitCode', 1)
              .having((e) => '$e', 'text', 'flutter clean exited with 1'),
        ),
      );
    });
  });

  group('FlutterBuildService.build targets', () {
    test('builds an Android App Bundle with the appbundle target', () async {
      final runner = ScriptedProcessRunner();

      await FlutterBuildService(runner).build(
        '/p',
        FlutterPlatform.android,
        sink,
        target: FlutterPlatform.appBundleTarget,
      );

      expect(runner.commands, ['flutter build appbundle']);
    });
  });

  group('FlutterBuildService.run', () {
    test(
      'runs the app as a daemon session, handed over once launched',
      () async {
        final daemon = FakeFlutterDaemon();
        final runner = FakeDaemonRunner(daemon);
        final sessions = <FlutterAppSession>[];
        final processes = [];
        final exitCode = FlutterBuildService(runner).run(
          '/p',
          'macos',
          BuildOutput(
            onOutput: output.add,
            onError: errors.add,
            onProcessStarted: processes.add,
            onAppStarted: sessions.add,
          ),
          mode: AppRunMode.release,
        );
        await pumpEventQueue();
        expect(runner.commands, ['flutter run --machine --release -d macos']);
        expect(processes, [daemon]);
        expect(sessions, isEmpty);

        daemon
          ..line('Built')
          ..launch(supportsRestart: false);
        await pumpEventQueue();
        expect(sessions, hasLength(1));
        expect(output, ['Built']);

        await daemon.exit(3);
        expect(await exitCode, 3);
      },
    );
  });

  group('FlutterBuildService.test', () {
    test('runs the given test files with line and branch coverage', () async {
      final runner = ScriptedProcessRunner();

      final exitCode = await FlutterBuildService(runner)
          .test('/p', sink, paths: ['test/a_test.dart'], coverage: true);

      expect(exitCode, 0);
      expect(runner.commands, [
        'flutter test --coverage --branch-coverage test/a_test.dart',
      ]);
    });

    test('prints a JSON event per line when asked, each handed over '
        'whole', () async {
      final runner = ScriptedProcessRunner();

      await FlutterBuildService(runner)
          .test('/p', sink, paths: ['test/a_test.dart'], asEvents: true);

      expect(runner.commands, [
        'flutter test --reporter=json test/a_test.dart',
      ]);
    });

    test('measures the tests of one name into a report of their own', () async {
      final runner = ScriptedProcessRunner();

      await FlutterBuildService(runner).test(
        '/p',
        sink,
        paths: ['test/a_test.dart'],
        coverage: true,
        coveragePath: '/tmp/lcov.info',
        name: 'Cart coverage',
      );

      expect(runner.commands, [
        'flutter test --coverage --branch-coverage '
            '--coverage-path=/tmp/lcov.info --plain-name Cart coverage '
            'test/a_test.dart',
      ]);
    });
  });
}
