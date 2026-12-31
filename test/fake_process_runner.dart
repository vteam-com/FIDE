import 'dart:convert';
import 'dart:io';

import 'package:fide/services/process_runner.dart';

/// A finished process exiting with [exitCode], having printed [stdout]
/// and [stderr].
ProcessResult processResult({
  int exitCode = 0,
  String stdout = '',
  String stderr = '',
}) => ProcessResult(0, exitCode, stdout, stderr);

/// A [ProcessRunner] running nothing: it records each command [run],
/// [runUntil] or [stream] is given and answers it from a script (its
/// output streamed to [stream]'s callbacks), and records each process
/// [start] launches, starting a harmless one instead.
class ScriptedProcessRunner extends ProcessRunner {
  /// Answers every command with [result] (by default exiting with
  /// [exitCode] after printing [stdout] and [stderr]), but those listed in
  /// [results] by their command line; runs [onRun] on each command first,
  /// and throws [error] instead of answering when given.
  ScriptedProcessRunner({
    ProcessResult? result,
    int exitCode = 0,
    String stdout = '',
    String stderr = '',
    this.results = const {},
    this.onRun,
    this.error,
    this.missing = const {},
  }) : result =
           result ??
           processResult(exitCode: exitCode, stdout: stdout, stderr: stderr);

  /// The answer to every command not in [results].
  final ProcessResult result;

  /// The answers by command line, the executable then its arguments
  /// joined by spaces.
  final Map<String, ProcessResult> results;

  /// Runs on each command, the executable then its arguments, before it
  /// is answered, as its process would change the disk.
  final void Function(List<String> command)? onRun;

  /// Thrown instead of answering, as by a command that can't start.
  final Object? error;

  /// The executables [isOnPath] doesn't find; every other one is.
  final Set<String> missing;

  /// Each command run, the executable then its arguments, in order.
  final List<List<String>> runs = [];

  /// Each command run, as its command line, with its folder.
  final List<(String, String?)> ran = [];

  /// The stop of each [runUntil].
  final List<Future<void>?> stops = [];

  /// Each process started, the executable then its arguments.
  final List<List<String>> started = [];

  /// The mode of each process started.
  final List<ProcessStartMode> modes = [];

  /// Each command line run, in order.
  List<String> get commands => [for (final (command, _) in ran) command];

  ProcessResult _answer(
    String executable,
    List<String> arguments,
    String? workingDirectory,
  ) {
    final command = [executable, ...arguments];
    final line = command.join(' ');
    runs.add(command);
    ran.add((line, workingDirectory));
    onRun?.call(command);
    if (error case final error?) throw error;
    return results[line] ?? result;
  }

  @override
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    Map<String, String> environment = const {},
  }) async => _answer(executable, arguments, workingDirectory);

  @override
  Future<bool> isOnPath(String executable) async =>
      !missing.contains(executable);

  @override
  Future<ProcessResult> runUntil(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Future<void>? stop,
  }) async {
    stops.add(stop);
    return _answer(executable, arguments, workingDirectory);
  }

  @override
  Future<int> stream(
    String executable,
    List<String> arguments, {
    required ProcessOutputCallback onStdout,
    required ProcessOutputCallback onStderr,
    String? workingDirectory,
    bool runInShell = true,
    bool byLine = false,
    void Function(Process process)? onStarted,
  }) async {
    final answer = _answer(executable, arguments, workingDirectory);
    for (final (text, sink) in [
      (answer.stdout, onStdout),
      (answer.stderr, onStderr),
    ]) {
      final printed = '$text'.trim();
      if (printed.isEmpty) continue;
      byLine
          ? const LineSplitter().convert(printed).forEach(sink)
          : sink(printed);
    }
    return answer.exitCode;
  }

  @override
  Future<Process> start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    ProcessStartMode mode = ProcessStartMode.normal,
  }) async {
    started.add([executable, ...arguments]);
    modes.add(mode);
    return Process.start('true', const []);
  }
}

/// A [ProcessRunner] running every command for real, recording each one
/// [run] or [start] launches (`runWithInput` through [start]), the
/// executable then its arguments.
class SpyProcessRunner extends ProcessRunner {
  /// Each command launched, the executable then its arguments, in order.
  final List<List<String>> launched = [];

  /// Each command line launched, in order.
  List<String> get commandLines => [
    for (final command in launched) command.join(' '),
  ];

  @override
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    Map<String, String> environment = const {},
  }) {
    launched.add([executable, ...arguments]);
    return super.run(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: runInShell,
      environment: environment,
    );
  }

  @override
  Future<Process> start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    ProcessStartMode mode = ProcessStartMode.normal,
  }) {
    launched.add([executable, ...arguments]);
    return super.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: runInShell,
      mode: mode,
    );
  }
}
