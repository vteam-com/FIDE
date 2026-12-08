import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/process_runner.dart';

/// Detects, installs and starts the local Ollama server, and downloads
/// its models.
///
/// Kept apart from `OllamaClient` so talking to the model and managing the
/// Ollama installation can change independently.
class OllamaInstaller {
  final ProcessRunner _runner;

  /// The operating system installed on, as `Platform.operatingSystem`
  /// names it: macOS and Linux install with Ollama's script, Windows by
  /// hand.
  final String operatingSystem;

  /// Creates an installer that launches commands through [_runner] on
  /// [operatingSystem] (the one FIDE runs on by default). Which steps run
  /// is the AI panel's `OllamaStatusNotifier`'s call.
  OllamaInstaller(this._runner, {String? operatingSystem})
    : operatingSystem = operatingSystem ?? Platform.operatingSystem;

  /// Downloads the model tagged [model], such as `mimo-v2.6:9b`.
  Future<void> downloadModel(String model) async {
    await _runner.runChecked(
      AppStrings.ollama,
      [AppStrings.pull, model],
      error: (result) =>
          Exception('Failed to download $model model: ${result.stderr}'),
    );
  }

  /// Installs Ollama with the official script, then downloads the model
  /// tagged [model].
  ///
  /// Throws on an [operatingSystem] the script does not support.
  Future<void> install(String model) async {
    switch (FlutterPlatform.fromId(operatingSystem)) {
      case FlutterPlatform.macos || FlutterPlatform.linux:
        await _runner.runChecked(
          AppStrings.sh,
          ['-c', 'curl -fsSL https://ollama.ai/install.sh | sh'],
          error: (result) =>
              Exception('Failed to install Ollama: ${result.stderr}'),
        );

        await downloadModel(model);
      case FlutterPlatform.windows:
        throw Exception(
          'Please install Ollama manually from https://ollama.ai/download for Windows.',
        );
      default:
        throw Exception(
          'Unsupported platform. Please install Ollama manually.',
        );
    }
  }

  /// Whether the `ollama` executable is on the PATH.
  Future<bool> isInstalled() {
    return _runner.succeeds('which', [AppStrings.ollama]);
  }

  /// Whether the Ollama server answers.
  Future<bool> isRunning() {
    return _runner.succeeds(AppStrings.ollama, ['list']);
  }

  /// Starts the Ollama server detached and waits until it answers, at
  /// most [AppDuration.ollamaStartupTimeout].
  Future<void> start() async {
    await _runner.start(AppStrings.ollama, [
      'serve',
    ], mode: ProcessStartMode.detached);
    final deadline = DateTime.now().add(AppDuration.ollamaStartupTimeout);
    while (!await isRunning() && DateTime.now().isBefore(deadline)) {
      await Future.delayed(AppDuration.ollamaStartupPoll);
    }
  }

  /// Starts the Ollama server when it is installed but doesn't answer, so
  /// an AI request works without the AI panel's setup having run first;
  /// returns whether it started it.
  Future<bool> startIfStopped() async {
    if (!await isInstalled() || await isRunning()) return false;
    await start();
    return true;
  }
}
