import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/services/model_http.dart';
import 'package:fide/services/ollama_model_catalog.dart';
import 'package:fide/services/process_runner.dart';
import 'package:http/http.dart' as http;

/// Detects, installs and starts the local Ollama server, and downloads
/// its models.
///
/// Kept apart from `OllamaClient` so talking to the model and managing the
/// Ollama installation can change independently.
class OllamaInstaller {
  /// Ollama's endpoint answering its version, the lightest request telling
  /// whether its server runs.
  static const String _versionPath = '/api/version';

  final ProcessRunner _runner;

  /// Ollama's HTTP API, asked whether its server runs.
  final ModelHttp _http;

  /// The operating system installed on, as `Platform.operatingSystem`
  /// names it: macOS and Linux install with Ollama's script, Windows by
  /// hand.
  final String operatingSystem;

  /// Creates an installer that launches commands through [_runner] on
  /// [operatingSystem] (the one FIDE runs on by default) and asks Ollama's
  /// server through [client]. Which steps run is the AI panel's
  /// `OllamaStatusNotifier`'s call.
  OllamaInstaller(this._runner, http.Client client, {String? operatingSystem})
    : _http = OllamaModelCatalog.httpOf(client),
      operatingSystem = operatingSystem ?? Platform.operatingSystem;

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

  /// Whether the `ollama` executable is on the PATH, found as the runner
  /// launches it.
  Future<bool> isInstalled() => _runner.isOnPath(DataKeys.ollama);

  /// Whether the Ollama server answers, asked over HTTP: never through the
  /// `ollama` command, which on macOS opens the Ollama app when its server
  /// doesn't answer, so checking the setup would start Ollama before any
  /// AI feature is asked for. A server answering with an error status
  /// runs.
  Future<bool> isRunning() => OllamaModelCatalog.answers(
    _http.json(
      OllamaModelCatalog.uriOf(_versionPath),
      AppDuration.ollamaProbeTimeout,
    ),
  );

  /// Starts the Ollama server detached and waits until it answers, at
  /// most [AppDuration.ollamaStartupTimeout]; throws, the failure worded
  /// (`Failed to start Ollama: …`), when it can't be launched.
  Future<void> start() async {
    try {
      await _runner.start(DataKeys.ollama, [
        'serve',
      ], mode: ProcessStartMode.detached);
    } on ProcessException catch (e) {
      throw Exception(ReadableError.failed(AiStrings.startOllama, e));
    }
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
