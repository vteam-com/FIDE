/// The providers of the local AI: Ollama, its models and the services asking
/// them.
library;

import 'package:fide/providers/local_model_notifier.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/services/ai_assistant.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/commit_message_writer.dart';
import 'package:fide/services/ollama_client.dart';
import 'package:fide/services/ollama_installer.dart';
import 'package:fide/services/ollama_model_catalog.dart';
import 'package:fide/services/project_template.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the shared [OllamaModelCatalog], which picks the local model
/// and says whether it can call tools: it prefers the model picked in
/// [localModelProvider].
final ollamaModelCatalogProvider = Provider<OllamaModelCatalog>((ref) {
  final catalog = OllamaModelCatalog(ref.watch(httpClientProvider));
  ref.listen(
    localModelProvider,
    (_ /*previous*/, tag) => catalog.preferred = tag,
    fireImmediately: true,
  );
  return catalog;
});

/// Provides the shared [OllamaClient], asking the model
/// [ollamaModelCatalogProvider] picks, which starts Ollama when it is
/// stopped, so every AI feature works whether the AI panel was opened or
/// not.
final ollamaClientProvider = Provider<OllamaClient>((ref) {
  final client = OllamaClient.withModels(
    ref.watch(ollamaModelCatalogProvider),
    ref.watch(httpClientProvider),
    startServer: ref.watch(ollamaInstallerProvider).startIfStopped,
  );
  ref.onDispose(client.dispose);
  return client;
});

/// Provides the [ChatModel] every AI feature asks; override in tests with
/// a fake model.
final chatModelProvider = Provider<ChatModel>(
  (ref) => ref.watch(ollamaClientProvider),
);

/// Provides the [AiAssistant] answering the AI panel's suggestions and
/// reviews.
final aiAssistantProvider = Provider<AiAssistant>(
  (ref) => AiAssistant(ref.watch(chatModelProvider)),
);

/// Provides the [CommitMessageWriter] behind the Git panel's AI commit
/// message.
final commitMessageWriterProvider = Provider<CommitMessageWriter>(
  (ref) => CommitMessageWriter(ref.watch(chatModelProvider)),
);

/// Provides the [ProjectTemplate] scaffolding the new-project wizard's
/// starter files.
final projectTemplateProvider = Provider<ProjectTemplate>(
  (ref) => ProjectTemplate(ref.watch(chatModelProvider)),
);

/// Provides the [OllamaInstaller] that installs and starts the local model.
final ollamaInstallerProvider = Provider<OllamaInstaller>(
  (ref) => OllamaInstaller(
    ref.watch(processRunnerProvider),
    ref.watch(httpClientProvider),
    operatingSystem: ref.watch(hostOperatingSystemProvider),
  ),
);
