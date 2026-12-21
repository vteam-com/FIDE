import 'dart:io';

import 'package:fide/services/ollama_installer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_process_runner.dart';

/// Tag of the model downloaded.
const String _model = 'mimo-v2.6:9b';

void main() {
  test('installs with the script on macOS and Linux, then downloads', () async {
    for (final os in ['macos', 'linux']) {
      final runner = ScriptedProcessRunner();
      final installer = OllamaInstaller(runner, operatingSystem: os);

      await installer.install(_model);

      expect(runner.commands, [
        'sh -c curl -fsSL https://ollama.ai/install.sh | sh',
        'ollama pull $_model',
      ]);
    }
  });

  test('asks for a manual install on Windows and unknown systems', () async {
    for (final os in ['windows', 'fuchsia']) {
      final runner = ScriptedProcessRunner();
      final installer = OllamaInstaller(runner, operatingSystem: os);

      await expectLater(installer.install(_model), throwsException);
      expect(runner.commands, isEmpty);
    }
  });

  test('defaults to the operating system FIDE runs on', () {
    expect(
      OllamaInstaller(ScriptedProcessRunner()).operatingSystem,
      Platform.operatingSystem,
    );
  });

  test('finds Ollama installed and running, and pulls the model', () async {
    final runner = ScriptedProcessRunner();
    final installer = OllamaInstaller(runner, operatingSystem: 'linux');

    expect(await installer.isInstalled(), isTrue);
    expect(await installer.isRunning(), isTrue);
    await installer.downloadModel(_model);
    expect(runner.commands.last, 'ollama pull $_model');
  });

  test('a failed model download throws', () async {
    final runner = ScriptedProcessRunner(
      results: {'ollama pull $_model': processResult(exitCode: 1)},
    );

    expect(OllamaInstaller(runner).downloadModel(_model), throwsException);
  });

  test('starts no server when it runs or Ollama is missing', () async {
    final missing = ScriptedProcessRunner(
      results: {'which ollama': processResult(exitCode: 1)},
    );
    final running = ScriptedProcessRunner();

    expect(await OllamaInstaller(missing).startIfStopped(), isFalse);
    expect(await OllamaInstaller(running).startIfStopped(), isFalse);
    expect(running.commands, ['which ollama', 'ollama list']);
  });
}
