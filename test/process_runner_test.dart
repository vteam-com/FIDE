import 'dart:async';
import 'dart:io';

import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_process_runner.dart';

/// Answers every command with [exitCode], `out` on stdout and `oops` on
/// stderr.
ScriptedProcessRunner _exitRunner(int exitCode) =>
    ScriptedProcessRunner(exitCode: exitCode, stdout: 'out', stderr: 'oops');

void main() {
  test('isOnPath finds a command as a launch would', () async {
    expect(await const ProcessRunner().isOnPath('sh'), isTrue);
    expect(
      await const ProcessRunner().isOnPath('fide-no-such-command'),
      isFalse,
    );
  });

  test('stream gives whole lines when asked, however they come', () async {
    final lines = <String>[];

    final exitCode = await const ProcessRunner().stream(
      'sh',
      ['-c', 'printf one; sleep 0.1; printf 1; echo; echo two'],
      onStdout: lines.add,
      onStderr: lines.add,
      byLine: true,
    );

    expect(exitCode, 0);
    expect(lines, ['one1', 'two']);
  });

  test('runChecked returns the result of the expected exit code', () async {
    final result = await _exitRunner(1)
        .runChecked('git', ['diff'], expectedExitCode: 1);

    expect(result.stdout, 'out');
  });

  test('runChecked throws the command and its stderr by default', () {
    expect(
      _exitRunner(1).runChecked('flutter', ['gen-l10n']),
      throwsA(
        isA<Exception>().having(
          (e) => '$e',
          'message',
          contains('flutter gen-l10n failed: oops'),
        ),
      ),
    );
  });

  test('runChecked words a failed action as every failure shown', () {
    expect(
      _exitRunner(1)
          .runChecked('ollama', ['pull'], failedAction: 'download the model'),
      throwsA(
        isA<Exception>().having(
          (e) => '$e',
          'message',
          contains('Failed to download the model: oops'),
        ),
      ),
    );
  });

  test('runChecked throws what the error builder makes', () {
    expect(
      _exitRunner(2).runChecked('pod', [
        'deintegrate',
      ], error: (result) => StateError('exit ${result.exitCode}')),
      throwsA(isA<StateError>().having((e) => e.message, 'message', 'exit 2')),
    );
  });

  test(
    'runUntil closes stdin, so a command reading it ends',
    () async {
      final result = await const ProcessRunner().runUntil(
        'cat',
        const [],
        stop: Completer<void>().future,
      );

      expect(result.exitCode, 0);
      expect(result.stdout, isEmpty);
    },
    skip: Platform.isWindows ? 'cat is not on Windows' : null,
    timeout: const Timeout(Duration(seconds: 10)),
  );
}
