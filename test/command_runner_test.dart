import 'dart:async';
import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/app_run_mode.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/task_durations_notifier.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_flutter_daemon.dart';
import 'notifier_container.dart';
import 'open_project_helper.dart';

const String _log = 'log';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late CommandRunner runner;

  /// A runner of a container of its own, telling the time with [clock],
  /// and that container.
  (CommandRunner, ProviderContainer) runnerOf({
    DateTime Function() clock = DateTime.now,
  }) {
    final container = prefsContainer(
      overrides: [
        commandRunnerProvider.overrideWith(() => CommandRunner(clock: clock)),
      ],
    );
    return (container.read(commandRunnerProvider.notifier), container);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    (runner, container) = runnerOf();
  });

  /// Runs action [id] with [command] on [runner], or [on], reporting
  /// build errors.
  Future<bool> run(
    String id,
    Future<int> Function() command, {
    CommandRunner? on,
  }) => (on ?? runner).run(
    id,
    logKey: _log,
    startMessages: const ['start'],
    command: (_) => command(),
    successMessage: 'ok',
    failureMessage: (code) => 'failed $code',
    errorPrefix: 'error: ',
    reportsBuildErrors: true,
  );

  test('a reset, as switching projects, forgets the build errors', () async {
    await run('build', () async => 1);
    expect(runner.state.buildErrors, isNotEmpty);

    runner.reset();

    expect(runner.state.buildErrors, isEmpty);
  });

  test('keeps the status and log of a run in the provider', () async {
    final exit = Completer<int>();
    final done = run('build', () => exit.future);

    expect(runner.state.isRunning('build'), isTrue);

    exit.complete(1);
    expect(await done, isFalse);
    final runs = runner.state;
    expect(runs.statusOf('build'), ActionStatus.error);
    expect(runs.logOf(_log).output, 'start\n');
    expect(runs.logOf(_log).errors, '${CommandRunner.failureMark}failed 1\n');
    expect(runs.buildErrors, '${CommandRunner.failureMark}failed 1\n');
  });

  test('stop kills the process and the run ends idle', () async {
    final done = runner.run(
      'run',
      logKey: _log,
      startMessages: const [],
      command: (output) async {
        final process = await Process.start('sleep', ['30']);
        output.onProcessStarted!(process);
        return process.exitCode;
      },
      successMessage: 'ok',
      failureMessage: (code) => 'failed $code',
      errorPrefix: 'error: ',
    );
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    runner.stop('run');

    expect(await done, isFalse);
    final runs = runner.state;
    expect(runs.statusOf('run'), ActionStatus.idle);
    expect(runs.logOf(_log).output, contains('Stopped'));
  });

  test('a project change ends every run and forgets its log', () async {
    final container = testContainer();
    final exit = Completer<int>();
    final done = run(
      'build',
      () => exit.future,
      on: container.read(commandRunnerProvider.notifier),
    );

    openProjectAt(container, '/other');
    exit.complete(0);
    await done;

    final runs = container.read(commandRunnerProvider);
    expect(runs.statusOf('build'), ActionStatus.idle);
    expect(runs.logOf(_log).output, isEmpty);
  });

  group('timing', () {
    late DateTime now;
    late CommandRunner timedRunner;
    late ProviderContainer timedContainer;

    /// The times the runs took to succeed, once recorded.
    Future<Map<String, Duration>> timed() async {
      await pumpEventQueue();
      return timedContainer.read(taskDurationsProvider);
    }

    setUp(() {
      now = DateTime(2026);
      (timedRunner, timedContainer) = runnerOf(clock: () => now);
    });

    test('times an action for the log it writes to', () async {
      await run('clean', () async => 0, on: timedRunner);

      final timings = timedRunner.state.timings;
      expect(timings[CommandRunner.timingKey(_log, 'clean')], isNotNull);
      // The same action of another platform, writing to its own log
      expect(timings[CommandRunner.timingKey('other', 'clean')], isNull);
    });

    test('times a run and records how long it took to succeed', () async {
      final exit = Completer<int>();
      final done = run('build', () => exit.future, on: timedRunner);
      expect(
        timedRunner
            .state
            .timings[CommandRunner.timingKey(_log, 'build')]!
            .isFinished,
        isFalse,
      );

      now = now.add(const Duration(seconds: 90));
      exit.complete(0);
      await done;

      const took = Duration(seconds: 90);
      expect(
        timedRunner.state.timings[CommandRunner.timingKey(_log, 'build')]!.took,
        took,
      );
      expect(await timed(), {CommandRunner.timingKey(_log, 'build'): took});
    });

    test(
      'times a failed run without expecting the next to take as long',
      () async {
        final exit = Completer<int>();
        final done = run('build', () => exit.future, on: timedRunner);

        now = now.add(const Duration(seconds: 3));
        exit.complete(1);
        await done;

        expect(
          timedRunner
              .state
              .timings[CommandRunner.timingKey(_log, 'build')]!
              .took,
          const Duration(seconds: 3),
        );
        expect(await timed(), isEmpty);
      },
    );
  });

  group('an app run', () {
    late FakeFlutterDaemon daemon;

    setUp(() => daemon = FakeFlutterDaemon());

    /// Runs the app of action [id] in debug mode, or release, through the
    /// fake daemon, and lets it launch.
    Future<Future<bool>> runApp({
      String id = 'debug',
      AppRunMode mode = AppRunMode.debug,
      CommandRunner? on,
      String? vmServiceUri,
    }) async {
      final runs = on ?? runner;
      final done = runs.run(
        id,
        logKey: _log,
        startMessages: const [],
        command: (output) =>
            FlutterBuildService(FakeDaemonRunner(daemon))
                .run('/p', 'macos', output, mode: mode),
        successMessage: 'ok',
        failureMessage: (code) => 'failed $code',
        errorPrefix: 'error: ',
        resetWhenDone: false,
        reportsBuildErrors: true,
      );
      await pumpEventQueue();
      expect(runs.state.statusOf(id), ActionStatus.running);
      daemon.launch(
        supportsRestart: mode == AppRunMode.debug,
        vmServiceUri: vmServiceUri,
      );
      await pumpEventQueue();
      return done;
    }

    ActionStatus status([String id = 'debug']) => runner.state.statusOf(id);

    test('is timed to its launch, not to its end', () async {
      // The run starts, then the app launches, then it ends
      final start = DateTime(2026);
      final times = [
        start,
        start.add(const Duration(seconds: 12)),
        start.add(const Duration(minutes: 30)),
      ];
      final (timedRunner, timedContainer) = runnerOf(
        clock: () => times.length > 1 ? times.removeAt(0) : times.single,
      );

      final done = await runApp(on: timedRunner);
      await daemon.exit(0);
      await done;

      const launch = Duration(seconds: 12);
      expect(
        timedRunner.state.timings[CommandRunner.timingKey(_log, 'debug')]!.took,
        launch,
      );
      await pumpEventQueue();
      expect(timedContainer.read(taskDurationsProvider), {
        CommandRunner.timingKey(_log, 'debug'): launch,
      });
    });

    test('turns live once the app has launched', () async {
      final done = await runApp();

      expect(status(), ActionStatus.live);
      expect(runner.state.isRunning('debug'), isTrue);
      expect(runner.state.reloadable, {'debug'});

      await daemon.exit(0);
      await done;
      expect(status(), ActionStatus.success);
      expect(runner.state.reloadable, isEmpty);
    });

    test('hot reloads, ringing meanwhile, and reports the errors', () async {
      daemon.answer = (_, _) => {'code': 1, 'message': "a.dart:1:2: Error: x"};
      final done = await runApp();

      final reload = runner.reloadApp('debug');
      expect(status(), ActionStatus.reloading);
      expect(runner.state.isAnyBusy(['debug']), isTrue);
      await reload;

      expect(status(), ActionStatus.live);
      expect(runner.state.buildErrors, contains('Error: x'));
      expect(runner.state.logOf(_log).errors, contains('Error: x'));

      daemon.answer = (_, _) => {'code': 0, 'message': ''};
      await runner.reloadApp('debug', HotReload.restart);
      expect(daemon.requests.last.params['fullRestart'], isTrue);
      expect(runner.state.buildErrors, isEmpty);

      runner.stop('debug');
      await done;
    });

    test('a reload asked while reloading follows it once', () async {
      final done = await runApp();

      final first = runner.reloadApp('debug');
      unawaited(runner.reloadApps());
      unawaited(runner.reloadApps(HotReload.restart));
      await first;

      expect(
        [for (final r in daemon.requests) r.params['fullRestart']],
        [false, true],
      );
      expect(status(), ActionStatus.live);

      runner.stop('debug');
      await done;
    });

    test('publishes the VM service of a debug app while it runs', () async {
      final done = await runApp(vmServiceUri: 'ws://127.0.0.1:1/ws');

      expect(runner.state.vmServices, {'debug': 'ws://127.0.0.1:1/ws'});

      await daemon.exit(0);
      await done;
      expect(runner.state.vmServices, isEmpty);
    });

    test('a release app does not hot reload', () async {
      final done = await runApp(id: 'run', mode: AppRunMode.release);

      expect(status('run'), ActionStatus.live);
      expect(runner.state.reloadable, isEmpty);
      await runner.reloadApps();
      expect(daemon.requests, isEmpty);

      runner.stop('run');
      await done;
    });

    test('stop asks the tool to stop the app and the run ends idle', () async {
      final done = await runApp();

      runner.stop('debug');

      expect(await done, isFalse);
      expect(daemon.methods, ['app.stop']);
      expect(status(), ActionStatus.idle);
      expect(runner.state.logOf(_log).output, contains('Stopped'));
    });

    test('a save hot reloads the apps running', () async {
      final container = testContainer();
      final runs = container.read(commandRunnerProvider.notifier);
      final done = await runApp(on: runs);

      container.read(savedFilesRevisionProvider.notifier).bump();
      await pumpEventQueue();

      expect(daemon.methods, ['app.restart']);
      runs.stop('debug');
      await done;
    });
  });

  test('shows a burst of log lines in one update', () async {
    const lines = 500;
    final exit = Completer<int>();
    late BuildOutput output;
    final done = runner.run(
      'run',
      logKey: _log,
      startMessages: const [],
      command: (o) {
        output = o;
        return exit.future;
      },
      successMessage: 'ok',
      failureMessage: (code) => 'failed $code',
      errorPrefix: 'error: ',
    );
    var publications = 0;
    final subscription = container.listen(
      commandRunnerProvider,
      (_, _) => publications++,
    );
    addTearDown(subscription.close);

    for (var i = 0; i < lines; i++) {
      output.onOutput('line $i');
    }
    expect(publications, 0);
    // Shown with the next update, as a new log
    final before = runner.state.logOf(_log);
    expect(before.output, isNot(contains('line ${lines - 1}')));

    await Future<void>.delayed(AppDuration.outputLogPublish * 2);
    expect(publications, 1);
    final after = runner.state.logOf(_log);
    expect(after.output, contains('line ${lines - 1}'));
    expect(identical(after, before), isFalse);

    output.onOutput('last line');
    exit.complete(0);
    await done;
    // The end of the run shows its last lines at once
    expect(publications, 2);
    expect(
      runner.state.logOf(_log).output,
      endsWith('last line\n${CommandRunner.successMark}ok\n'),
    );
  });

  test('narrates a failed flutter command in the log', () async {
    await runner.run(
      'clean',
      logKey: _log,
      startMessages: const [],
      command: (output) async => throw const BuildException('pub get', 1),
      successMessage: 'ok',
      failureMessage: (code) => 'failed $code',
      errorPrefix: 'error: ',
    );

    final log = runner.state.logOf(_log);
    expect(
      log.errors,
      '${CommandRunner.failureMark}error: Flutter pub get failed with exit code 1\n',
    );
  });
}
