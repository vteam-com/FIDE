import 'dart:async';
import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/command_runs.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/models/output_log.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/run_timing.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/task_durations_notifier.dart';
import 'package:fide/services/debouncer.dart';
import 'package:fide/services/flutter_app_session.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/generations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'command_runner.build_narration.dart';

/// Error output of the last failed Execute panel action, hot reload or
/// build the AI agent checked its work with; empty once one succeeds, and
/// when the project changes. The AI panel's Fix Build sends it to the
/// model. Owned by [commandRunnerProvider] ([CommandRuns.buildErrors]).
final lastBuildErrorsProvider = Provider<String>(
  (ref) => ref.watch(commandRunnerProvider.select((runs) => runs.buildErrors)),
);

/// The last failed build's errors ([lastBuildErrorsProvider]) read by
/// code ([BuildFailure.read]), paths relative to the open project: read
/// once per failure, for the console's fix and the AI's Fix Build.
final lastBuildFailureProvider = Provider<BuildFailure>(
  (ref) => BuildFailure.read(
    ref.watch(lastBuildErrorsProvider),
    projectPath: ref.watch(currentProjectPathProvider),
  ),
);

/// The panel actions' runs, which outlive the panels: switching tabs keeps
/// `flutter run` going and its log visible. Every run stops when the
/// project changes or closes, and each save hot reloads the apps running.
final commandRunnerProvider = NotifierProvider<CommandRunner, CommandRuns>(
  CommandRunner.new,
);

/// Runs command-backed panel actions (build, run, test...), keeping one
/// status and one live process per action id, so actions run side by side
/// and each can be stopped, and their output in logs keyed by the caller.
///
/// An app run ([BuildOutput.onAppStarted]) turns [ActionStatus.live] once
/// launched, then [reloadApp] hot reloads it, and stopping it asks the
/// Flutter tool to stop the app before killing the tool.
///
/// Each run is timed ([CommandRuns.timings]) until it has its result: it
/// ends, or the app it runs goes live; the time a run took to succeed is
/// handed to [taskDurationsProvider], as what its next run should take.
///
/// Processes are killed only by [stop], [reset] or disposal. Log lines
/// are shown at most every [AppDuration.outputLogPublish], so a burst of
/// output doesn't rebuild its views once per line; status changes, and
/// the lines written before them, are shown at once.
class CommandRunner extends Notifier<CommandRuns> {
  /// Creates a runner keeping the errors of each run with
  /// `reportsBuildErrors` (none after a success) as
  /// [CommandRuns.buildErrors], and reporting the time each run took to
  /// succeed, under its [timingKey], to [taskDurationsProvider]; [clock]
  /// tells the time, for tests.
  CommandRunner({this._clock = DateTime.now});

  /// The key the time action [id] took is kept under: one per log, as an
  /// action of the same id builds each platform, writing to the
  /// platform's log.
  static String timingKey(String logKey, String id) => '$logKey/$id';

  /// Mark before the line closing a run that succeeded.
  static const String successMark = '✓ ';

  /// Mark before the line closing a run that failed or threw.
  static const String failureMark = '✗ ';

  /// Line closing a run [stop] ended.
  static const String stoppedLine = AppStrings.stopped;

  /// Superseded by [reset], so runs it ended stop reporting.
  final Generations _generations = Generations();

  final DateTime Function() _clock;

  final Map<String, Process> _processes = {};

  final Set<String> _stopping = {};

  /// The sessions of the apps launched, by action id.
  final Map<String, FlutterAppSession> _apps = {};

  /// Reloads asked while the app was reloading, by action id: a hot
  /// restart when any asked for one.
  final Map<String, HotReload> _pendingReloads = {};

  /// Pending publication of log lines written since the last one.
  final Throttle _logPublish = Throttle(AppDuration.outputLogPublish);

  /// The lines written to each log since it was last published, by log
  /// key: [_publish] replaces each log with them applied.
  final Map<String, OutputLogChange> _unpublished = {};

  /// Discards the text of log [logKey].
  void clearLog(String logKey) {
    _write(logKey, (log) => log.clear());
    _publish(state.statuses);
  }

  /// Keeps [errors] as the last build's, for the AI's Fix Build, such as
  /// those of the build the AI agent checks its work with; none after a
  /// success.
  void reportBuildErrors(String errors) {
    if (!ref.mounted || errors == state.buildErrors) return;
    _publish(state.statuses, buildErrors: errors);
  }

  /// Starts with no runs; stops every run when the project changes or
  /// closes, or the runner is disposed, and hot reloads the apps running
  /// at each save.
  @override
  CommandRuns build() {
    ref.listen(openProjectPath, (_, _) => reset());
    ref.listen(savedFilesRevisionProvider, (_, _) => reloadApps());
    ref.onDispose(() {
      _logPublish.cancel();
      _killAll();
    });
    return const CommandRuns();
  }

  /// Stops every run and forgets every status and log, e.g. when the
  /// project closes.
  void reset() {
    _generations.supersede();
    _killAll();
    _logPublish.cancel();
    _unpublished.clear();
    state = const CommandRuns();
  }

  /// Runs action [id]: clears log [logKey], marks the action running with
  /// [startMessages], then records success or failure from the exit code
  /// [command] returns or the error it throws. [command] reports through
  /// the [BuildOutput] it is given, which writes to the log and tracks the
  /// processes it starts. Returns whether it succeeded.
  ///
  /// The run ends with [successMessage], [failureMessage] or [errorPrefix]
  /// then the error, each after its [successMark] or [failureMark]: every
  /// panel's runs close alike.
  ///
  /// The status returns to idle after a pause, except when [resetWhenDone]
  /// is false (app runs), whose final state stays visible. The action
  /// turns [ActionStatus.live] once the app it runs has launched. With
  /// [reportsBuildErrors], the errors of a failure, or none after a
  /// success, become [CommandRuns.buildErrors] for the AI's Fix Build.
  Future<bool> run(
    String id, {
    required String logKey,
    required List<String> startMessages,
    required Future<int> Function(BuildOutput output) command,
    required String successMessage,
    required String Function(int) failureMessage,
    required String errorPrefix,
    bool resetWhenDone = true,
    bool reportsBuildErrors = false,
  }) async {
    // A reset ends this run: whatever it still reports is dropped
    final generation = _generations.current;
    bool isCurrent() => ref.mounted && _generations.holds(generation);
    void write(void Function(OutputLogChange log) change) {
      if (isCurrent()) _write(logKey, change);
    }

    final timingKey = CommandRunner.timingKey(logKey, id);
    // Ends the run with [status], its timing too
    void setStatus(ActionStatus status) {
      if (isCurrent()) {
        _finish(
          id,
          status,
          timingKey: timingKey,
          record: status == ActionStatus.success,
        );
      }
    }

    write((log) {
      log.clear();
      startMessages.forEach(log.addOutput);
    });
    if (isCurrent()) {
      _publish(
        {...state.statuses, id: ActionStatus.running},
        timings: {...state.timings, timingKey: RunTiming(_clock())},
      );
    }

    var succeeded = false;
    try {
      final exitCode = await command(
        BuildOutput(
          onOutput: (text) => write((log) => log.addOutput(text)),
          onError: (text) => write((log) => log.addError(text)),
          // Later steps of a stopped or ended run don't get to run
          onProcessStarted: (process) {
            if (isCurrent() && !_stopping.contains(id)) {
              _processes[id] = process;
            } else {
              process.kill();
            }
          },
          onAppStarted: (session) {
            if (isCurrent() && !_stopping.contains(id)) {
              _addApp(id, session, timingKey);
            } else {
              unawaited(session.stop());
            }
          },
        ),
      );
      final stopped = _stopping.contains(id);
      succeeded = !stopped && exitCode == 0;
      if (stopped) {
        write((log) => log.addOutput(stoppedLine));
        setStatus(ActionStatus.idle);
      } else if (succeeded) {
        write((log) => log.addOutput('$successMark$successMessage'));
        setStatus(ActionStatus.success);
      } else {
        write(
          (log) => log.addFailure('$failureMark${failureMessage(exitCode)}'),
        );
        setStatus(ActionStatus.error);
      }
    } on BuildException catch (e) {
      write(
        (log) => log.addFailure(
          '$failureMark$errorPrefix${BuildNarration.failed(e)}',
        ),
      );
      setStatus(ActionStatus.error);
    } catch (e) {
      write(
        (log) => log.addFailure(
          '$failureMark$errorPrefix${ReadableError.describe(e)}',
        ),
      );
      setStatus(ActionStatus.error);
    } finally {
      if (isCurrent()) {
        _processes.remove(id);
        _stopping.remove(id);
        _removeApp(id);
      }
    }
    if (reportsBuildErrors && isCurrent()) {
      reportBuildErrors(succeeded ? '' : state.logOf(logKey).errors);
    }
    if (resetWhenDone) {
      Future.delayed(AppDuration.buildStatusResetDelay, () {
        if (isCurrent() && !state.isRunning(id)) {
          _setStatus(id, ActionStatus.idle);
        }
      });
    }
    return succeeded;
  }

  /// Applies the saved code to the app action [id] runs with [kind]; a
  /// hot reload that can't apply a change restarts it
  /// ([FlutterAppSession.reloadOrRestart]). The action has the status of
  /// the kind applying meanwhile, and a reload asked then follows it, once.
  /// Its errors, or none after a success, become [CommandRuns.buildErrors]
  /// for the AI's Fix Build. Does nothing unless the app is live and hot
  /// reloads.
  Future<void> reloadApp(String id, [HotReload kind = HotReload.reload]) async {
    final app = _apps[id];
    if (app == null || !state.reloadable.contains(id)) return;
    final status = state.statusOf(id);
    if (status.isReloading) {
      if (_pendingReloads[id] != HotReload.restart) _pendingReloads[id] = kind;
      return;
    }
    if (status != ActionStatus.live) return;
    _setStatus(id, kind.status);
    final error = switch (kind) {
      HotReload.reload => await app.reloadOrRestart(
        onRestart: () {
          if (_apps[id] == app) _setStatus(id, HotReload.restart.status);
        },
      ),
      HotReload.restart => await app.reload(full: true),
    };
    // Stopped, ended or reset meanwhile
    if (_apps[id] != app) return;
    _setStatus(id, ActionStatus.live);
    reportBuildErrors(error ?? '');
    final pending = _pendingReloads.remove(id);
    if (pending != null) await reloadApp(id, pending);
  }

  /// Applies the saved code with [kind] to every app running that hot
  /// reloads ([reloadApp]).
  Future<void> reloadApps([HotReload kind = HotReload.reload]) =>
      Future.wait([for (final id in state.reloadable) reloadApp(id, kind)]);

  /// Stops action [id], if it has a process running: asks the Flutter tool
  /// to stop the app it launched, else kills the process.
  void stop(String id) {
    final app = _apps[id];
    final process = _processes[id];
    if (app == null && process == null) return;
    _stopping.add(id);
    if (app != null) {
      unawaited(app.stop());
    } else {
      process?.kill();
    }
  }

  /// Keeps the [session] of the app action [id] launched, which turns it
  /// live: its launch is the run's result, timed under [timingKey].
  void _addApp(String id, FlutterAppSession session, String timingKey) {
    _apps[id] = session;
    final vmService = session.vmServiceUri;
    _finish(
      id,
      ActionStatus.live,
      timingKey: timingKey,
      record: true,
      reloadable: session.supportsRestart
          ? {...state.reloadable, id}
          : state.reloadable,
      vmServices: vmService == null
          ? null
          : {...state.vmServices, id: vmService},
    );
  }

  /// Sets action [id] to [status], the result of its run, finishing the
  /// run's timing, kept under [timingKey]; with [record], the time it took
  /// goes to [taskDurationsProvider], unless the run already had its
  /// result (an app that went live, then ended). [reloadable] and
  /// [vmServices] are as for [_publish].
  void _finish(
    String id,
    ActionStatus status, {
    required String timingKey,
    bool record = false,
    Set<String>? reloadable,
    Map<String, String>? vmServices,
  }) {
    final timing = state.timings[timingKey];
    final finished = timing?.finishedAt(_clock());
    _publish(
      {...state.statuses, id: status},
      reloadable: reloadable,
      vmServices: vmServices,
      timings: finished == null
          ? null
          : {...state.timings, timingKey: finished},
    );
    final took = finished?.took;
    if (record && took != null && !identical(finished, timing)) {
      unawaited(
        ref.read(taskDurationsProvider.notifier).record(timingKey, took),
      );
    }
  }

  /// Forgets the app of action [id], once its run ends.
  void _removeApp(String id) {
    _apps.remove(id);
    _pendingReloads.remove(id);
    if (!state.reloadable.contains(id) && !state.vmServices.containsKey(id)) {
      return;
    }
    _publish(
      state.statuses,
      reloadable: {...state.reloadable}..remove(id),
      vmServices: {...state.vmServices}..remove(id),
    );
  }

  /// Stops every app and kills every other live process.
  void _killAll() {
    for (final app in _apps.values) {
      unawaited(app.stop());
    }
    for (final MapEntry(:key, value: process) in _processes.entries) {
      if (!_apps.containsKey(key)) process.kill();
    }
    _apps.clear();
    _pendingReloads.clear();
    _processes.clear();
    _stopping.clear();
  }

  /// Publishes [statuses] with the logs as they are now, each replaced
  /// with the lines still waiting for [_logPublish], the [reloadable] apps,
  /// the [vmServices] of the apps debugged, the runs' [timings] and the
  /// last [buildErrors]; the current ones of those not given.
  void _publish(
    Map<String, ActionStatus> statuses, {
    Set<String>? reloadable,
    Map<String, String>? vmServices,
    Map<String, RunTiming>? timings,
    String? buildErrors,
  }) {
    _logPublish.cancel();
    var logs = state.logs;
    if (_unpublished.isNotEmpty) {
      logs = {
        ...logs,
        for (final MapEntry(:key, value: change) in _unpublished.entries)
          key: (logs[key] ?? OutputLog.empty).apply(change),
      };
      _unpublished.clear();
    }
    state = CommandRuns(
      statuses: statuses,
      logs: logs,
      reloadable: reloadable ?? state.reloadable,
      vmServices: vmServices ?? state.vmServices,
      timings: timings ?? state.timings,
      buildErrors: buildErrors ?? state.buildErrors,
    );
  }

  /// Sets the status of action [id].
  void _setStatus(String id, ActionStatus status) =>
      _publish({...state.statuses, id: status});

  /// Records [change] to log [logKey] among the lines waiting to be
  /// published: a new log is published at once, more lines within
  /// [AppDuration.outputLogPublish], each publication replacing the log.
  void _write(String logKey, void Function(OutputLogChange log) change) {
    change(_unpublished.putIfAbsent(logKey, OutputLogChange.new));
    if (!state.logs.containsKey(logKey)) {
      _publish(state.statuses);
      return;
    }
    _logPublish.run(() => _publish(state.statuses));
  }
}
