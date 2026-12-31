import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/services/executable_path.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:logging/logging.dart';

/// Receives the output of a streamed process, one trimmed non-empty chunk at a time.
typedef ProcessOutputCallback = void Function(String text);

/// Single seam for launching external commands (git, flutter, pod, ollama...).
///
/// Services take a [ProcessRunner] instead of calling [Process] directly so
/// tests can substitute a fake that records commands and returns canned
/// results.
class ProcessRunner {
  static final Logger _logger = Logger('ProcessRunner');

  /// The command running the Flutter tool, found on the login shell's
  /// `PATH`; always launched in a shell, as it is a shell script.
  static const String flutterExecutable = 'flutter';

  /// Creates a runner that executes real system processes in FIDE's own
  /// environment, adding no variable: for tests and tools started from a
  /// terminal, whose `PATH` already is the login shell's.
  const ProcessRunner() : _environment = _noVariables;

  /// Creates a runner that executes real system processes, setting the
  /// variables [_environment] reads on them, such as the login shell's
  /// `PATH` and locale ([LoginShellEnvironment.load]) in the app.
  const ProcessRunner.withEnvironment(this._environment);

  /// Reads the variables set on every launched process.
  final EnvironmentLoader _environment;

  /// The [EnvironmentLoader] adding no variable.
  static Future<Map<String, String>> _noVariables() async => const {};

  /// Logs that [executable] failed to start or gave unreadable output
  /// with [error], which the caller turns into no result; returns null.
  static Null _dropped(String executable, Exception error) {
    _logger.fine('$executable gave no result: $error');
    return null;
  }

  /// Whether [executable] launches in a shell: when asked, and always for
  /// [flutterExecutable], so no caller has to remember it.
  static bool _inShell(String executable, bool runInShell) =>
      runInShell || executable == flutterExecutable;

  /// [executable] found on [variables]' `PATH` ([ExecutablePath.resolve]),
  /// as `Process` looks a bare name up on FIDE's own `PATH`; left as named
  /// when launched [inShell], as the shell reads the `PATH` it is given.
  static String _located(
    String executable,
    Map<String, String> variables, {
    required bool inShell,
  }) => inShell ? executable : ExecutablePath.resolve(executable, variables);

  /// Whether [executable] is found as this runner launches it: a bare
  /// name on the login shell's `PATH` ([ExecutablePath.resolve]), else on
  /// FIDE's own, which every launched process inherits.
  Future<bool> isOnPath(String executable) async {
    final found = ExecutablePath.resolve(executable, {
      ...Platform.environment,
      ...await _environment(),
    });
    return found.contains(Platform.pathSeparator) && File(found).existsSync();
  }

  /// Runs [executable] to completion and returns its collected output;
  /// [environment] sets variables on top of those it inherits, such as
  /// `GIT_INDEX_FILE` pointing git at another index.
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    Map<String, String> environment = const {},
  }) async {
    final variables = {...await _environment(), ...environment};
    final inShell = _inShell(executable, runInShell);
    return Process.run(
      _located(executable, variables, inShell: inShell),
      arguments,
      workingDirectory: workingDirectory,
      environment: variables,
      runInShell: inShell,
    );
  }

  /// Runs [executable] like [run] and returns its result when it exits
  /// with [expectedExitCode].
  ///
  /// Otherwise throws what [error] builds from the result; else, given
  /// [failedAction], such as `download the model`, an [Exception] worded
  /// as every failure shown is (`Failed to download the model: <stderr>`,
  /// [AppStrings.failed]); else one naming the command, with its stderr.
  Future<ProcessResult> runChecked(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    int expectedExitCode = 0,
    String? failedAction,
    Object Function(ProcessResult result)? error,
  }) async {
    final result = await run(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: runInShell,
    );
    if (result.exitCode == expectedExitCode) return result;
    final stderr = '${result.stderr}'.trim();
    throw error?.call(result) ??
        Exception(
          failedAction == null
              ? AppStrings.executableArgumentsFailedStderr(
                  executable,
                  arguments.join(' '),
                  stderr,
                )
              : AppStrings.failed(failedAction, stderr),
        );
  }

  /// Runs [executable] like [run], killing it as soon as [stop] completes,
  /// such as when a newer run supersedes it; its result then has the
  /// signal's exit code. Without [stop] it is [run]. Its stdin is closed,
  /// as [run]'s is, so a command asking a question gets no answer rather
  /// than waiting for one.
  Future<ProcessResult> runUntil(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Future<void>? stop,
  }) async {
    if (stop == null) {
      return run(executable, arguments, workingDirectory: workingDirectory);
    }
    final process = await start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
    );
    unawaited(stop.then((_) => process.kill()));
    unawaited(process.stdin.close());
    return _resultOf(process);
  }

  /// Runs [executable] with [input] written to its stdin, then collects its
  /// UTF-8 output like [run].
  Future<ProcessResult> runWithInput(
    String executable,
    List<String> arguments,
    String input, {
    String? workingDirectory,
  }) async {
    final process = await start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
    );
    // Its output read from the start: a full pipe would block it while it
    // is still sent its input
    final result = _resultOf(process);
    process.stdin.add(utf8.encode(input));
    await process.stdin.close();
    return result;
  }

  /// The exit code of [process] and its UTF-8 output, collected from now
  /// until it exits.
  static Future<ProcessResult> _resultOf(Process process) async {
    final stdout = process.stdout.transform(utf8.decoder).join();
    final stderr = process.stderr.transform(utf8.decoder).join();
    return ProcessResult(
      process.pid,
      await process.exitCode,
      await stdout,
      await stderr,
    );
  }

  /// Runs [executable] and returns its raw stdout bytes when it exits 0,
  /// or null when it fails or can't be started: for binary output such as
  /// `git show` of an image.
  Future<Uint8List?> bytesOf(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) async {
    try {
      final variables = await _environment();
      final result = await Process.run(
        ExecutablePath.resolve(executable, variables),
        arguments,
        workingDirectory: workingDirectory,
        environment: variables,
        stdoutEncoding: null,
      );
      if (result.exitCode != 0) return null;
      return Uint8List.fromList(result.stdout as List<int>);
    } on IOException catch (error) {
      return _dropped(executable, error);
    }
  }

  /// Runs [executable] with [environment] as [run] does and returns its
  /// stdout when it exits 0, or null when it fails or can't be started (for
  /// example, when it isn't installed).
  Future<String?> outputOf(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    Map<String, String> environment = const {},
  }) async {
    try {
      final result = await run(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        runInShell: runInShell,
        environment: environment,
      );
      return result.exitCode == 0 ? result.stdout.toString() : null;
    } on IOException catch (error) {
      return _dropped(executable, error);
    } on FormatException catch (error) {
      return _dropped(executable, error);
    }
  }

  /// Whether [executable] runs and exits 0; false when it can't be started.
  Future<bool> succeeds(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) async {
    return await outputOf(
          executable,
          arguments,
          workingDirectory: workingDirectory,
        ) !=
        null;
  }

  /// Starts [executable] and returns the live process handle.
  Future<Process> start(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    ProcessStartMode mode = ProcessStartMode.normal,
  }) async {
    final variables = await _environment();
    final inShell = _inShell(executable, runInShell);
    return Process.start(
      _located(executable, variables, inShell: inShell),
      arguments,
      workingDirectory: workingDirectory,
      environment: variables,
      runInShell: inShell,
      mode: mode,
    );
  }

  /// Starts [executable], forwards each trimmed non-empty stdout/stderr chunk
  /// to [onStdout]/[onStderr], and completes with the exit code once both
  /// streams are drained.
  ///
  /// [onStarted] receives the process handle so callers can kill it.
  Future<int> stream(
    String executable,
    List<String> arguments, {
    required ProcessOutputCallback onStdout,
    required ProcessOutputCallback onStderr,
    String? workingDirectory,
    bool runInShell = true,
    bool byLine = false,
    void Function(Process)? onStarted,
  }) async {
    final process = await start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: runInShell,
    );
    onStarted?.call(process);

    Future<void> pipe(Stream<List<int>> source, ProcessOutputCallback sink) {
      final printed = source.transform(const SystemEncoding().decoder);
      final parts = byLine ? printed.transform(const LineSplitter()) : printed;
      return parts.forEach((data) {
        final text = data.trim();
        if (text.isNotEmpty) {
          sink(text);
        }
      });
    }

    final drained = Future.wait([
      pipe(process.stdout, onStdout),
      pipe(process.stderr, onStderr),
    ]);
    final exitCode = await process.exitCode;
    await drained;
    return exitCode;
  }

  /// The arguments of `powershell` running [script] as written: without
  /// the user's profile, and never waiting for input.
  static List<String> powerShellArguments(String script) => [
    '-NoProfile',
    '-NonInteractive',
    '-Command',
    script,
  ];

  /// [text] as a PowerShell string literal: single-quoted, so nothing in
  /// it expands, each single quote in it doubled.
  static String powerShellLiteral(String text) =>
      "'${text.replaceAll("'", "''")}'";
}
