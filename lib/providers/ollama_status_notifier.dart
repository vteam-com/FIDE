import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/models/ollama_step.dart';
import 'package:fide/providers/local_model_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/ollama_installer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

/// The local Ollama setup, checked once for the app and kept, so an
/// install in progress survives hiding the AI panel or switching tabs;
/// checked again when another model is picked.
final ollamaStatusProvider =
    AsyncNotifierProvider<OllamaStatusNotifier, OllamaStep>(
      OllamaStatusNotifier.new,
    );

/// Whether an Ollama install, start or model download is running, until
/// the setup is checked again. Kept apart from [ollamaStatusProvider] so
/// watching it, as the AI tab's ring does, never runs the setup check.
final ollamaSetupRunningProvider = settableProvider<bool>((_ /*ref*/) => false);

/// Checks the Ollama setup, with the model picked in [localModelProvider],
/// and runs the step that completes it: install, start or model download.
class OllamaStatusNotifier extends AsyncNotifier<OllamaStep> {
  static final Logger _logger = Logger('OllamaStatusNotifier');

  OllamaInstaller get _installer => ref.read(ollamaInstallerProvider);

  /// Tag of the model picked, which the setup downloads.
  String get _picked => ref.read(localModelProvider);

  @override
  Future<OllamaStep> build() {
    // Checked again with each model picked, which the client follows
    ref.watch(localModelProvider);
    // Checked again each time a request started Ollama
    final starts = ref
        .read(ollamaClientProvider)
        .serverStarts
        .listen((_) => ref.invalidateSelf());
    ref.onDispose(starts.cancel);
    return _check();
  }

  /// Runs the action of the current step, shown running through
  /// [ollamaSetupRunningProvider], then checks the setup again. Returns
  /// what was done; throws when the action fails. Does nothing while a
  /// step runs or once ready.
  Future<String?> fix() async {
    final tag = _picked;
    return switch (state.value) {
      OllamaStep.notInstalled => _run(
        () => _installer.install(tag),
        AiStrings.ollamaInstalledAndStarted(LocalModel.labelOf(tag)),
      ),
      OllamaStep.notRunning => _run(_installer.start, AiStrings.ollamaStarted),
      OllamaStep.noModel => _download(tag),
      _ => null,
    };
  }

  /// Makes the model tagged [tag] the one the AI answers with, saved for
  /// the next launch, downloading it first when Ollama runs without it.
  /// Returns what was done, null when there was nothing to download;
  /// throws when the download fails.
  Future<String?> use(String tag) async {
    final step = state.value;
    // Checks the setup again with it
    await ref.read(localModelProvider.notifier).select(tag);
    final canDownload = step == OllamaStep.ready || step == OllamaStep.noModel;
    final models = ref.read(ollamaModelCatalogProvider);
    if (!canDownload || models.downloaded.contains(tag)) return null;
    return _download(tag);
  }

  /// Downloads the model tagged [tag]; see [_run].
  Future<String?> _download(String tag) => _run(
    () => _installer.downloadModel(tag),
    AiStrings.modelDownloaded(LocalModel.labelOf(tag)),
  );

  /// Runs [action], shown running through [ollamaSetupRunningProvider],
  /// then checks the setup again; returns [done], or null without running
  /// it while another action runs. Throws when [action] fails.
  Future<String?> _run(Future<void> Function() action, String done) async {
    final running = ref.read(ollamaSetupRunningProvider.notifier);
    if (ref.read(ollamaSetupRunningProvider)) return null;
    running.set(true);
    try {
      await action();
    } finally {
      state = AsyncData(await _check());
      running.set(false);
    }
    return done;
  }

  /// The first missing piece of the setup, or [OllamaStep.ready].
  Future<OllamaStep> _check() async {
    try {
      if (!await _installer.isInstalled()) return OllamaStep.notInstalled;
      if (!await _installer.isRunning()) return OllamaStep.notRunning;
      final model = await ref.read(ollamaModelCatalogProvider).resolveModel();
      return model == null ? OllamaStep.noModel : OllamaStep.ready;
    } on Exception catch (e) {
      _logger.fine('Ollama not available', e);
      return OllamaStep.notInstalled;
    }
  }
}
