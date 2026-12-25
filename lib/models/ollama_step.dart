import 'package:fide/constants/app_strings.dart';

/// Where the local Ollama setup stands: the first missing piece, or
/// ready.
enum OllamaStep {
  /// The `ollama` executable is missing.
  notInstalled(AiStrings.ollamaIsNotInstalled, AiStrings.installOllama),

  /// Ollama is installed but its server does not answer.
  notRunning(AiStrings.ollamaIsInstalledButNot, AiStrings.runOllama),

  /// The server runs but no usable model is downloaded.
  noModel(AiStrings.ollamaIsRunningButNo, AiStrings.downloadModel),

  /// Ollama and a model are ready.
  ready(AiStrings.ollamaIsReadyToUse);

  const OllamaStep(this.message, [this.actionLabel]);

  /// What the setup card says at this step.
  final String message;

  /// Label of the button that fixes this step; null when there is nothing
  /// to do.
  final String? actionLabel;
}
