import 'package:fide/constants/app_strings.dart';

/// Where the local Ollama setup stands: the first missing piece, or
/// ready.
enum OllamaStep {
  /// The `ollama` executable is missing.
  notInstalled(
    'Ollama is not installed.',
    'Install Ollama',
    'Error installing Ollama',
  ),

  /// Ollama is installed but its server does not answer.
  notRunning(
    'Ollama is installed but not running.',
    'Run Ollama',
    'start Ollama',
  ),

  /// The server runs but no usable model is downloaded.
  noModel(
    'Ollama is running but no model is downloaded.',
    AppStrings.downloadModel,
    'download the model',
  ),

  /// Ollama and a model are ready.
  ready('Ollama is ready to use!');

  const OllamaStep(this.message, [this.actionLabel, this.failedAction]);

  /// What the setup card says at this step.
  final String message;

  /// Label of the button that fixes this step; null when there is nothing
  /// to do.
  final String? actionLabel;

  /// What fixing this step does, as the message saying it failed names
  /// it: `start Ollama`.
  final String? failedAction;
}
