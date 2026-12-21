import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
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
    await _runner.runChecked(DataKeys.ollama, [
      DataKeys.pull,
      model,
    ], failedAction: AiStrings.downloadModelModel(model));
  }

  /// Installs Ollama with the official script, then downloads the model
  /// tagged [model].
  ///
  /// Throws on an [operatingSystem] the script does not support.
  Future<void> install(String model) async {
    switch (FlutterPlatform.fromId(operatingSystem)) {
      case FlutterPlatform.macos || FlutterPlatform.linux:
        await _runner.runChecked(DataKeys.sh, [
          '-c',
          'curl -fsSL https://ollama.ai/install.sh | sh',
        ], failedAction: AiStrings.installOllamaAction);

        await downloadModel(model);
      case FlutterPlatform.windows:
        throw Exception(AiStrings.pleaseInstallOllamaManuallyFrom);
      default:
        throw Exception(AiStrings.unsupportedPlatformPleaseInstallOllama);
    }
  }

  /// Whether the `ollama` executable is on the PATH.
  Future<bool> isInstalled() {
    return _runner.succeeds('which', [DataKeys.ollama]);
  }

  /// Whether the Ollama server answers.
  Future<bool> isRunning() {
    return _runner.succeeds(DataKeys.ollama, ['list']);
  }

  /// Starts the Ollama server detached and waits until it answers, at
  /// most [AppDuration.ollamaStartupTimeout].
  Future<void> start() async {
    await _runner.start(DataKeys.ollama, [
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
