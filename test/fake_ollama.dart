import 'dart:io';

import 'package:fide/models/ollama_step.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/ollama_installer.dart';
import 'package:fide/services/ollama_model_catalog.dart';
import 'package:fide/services/process_runner.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// What a request to an Ollama server not running meets.
const SocketException ollamaRefused = SocketException('refused');

/// Ollama's server stopped: every request is refused ([ollamaRefused]).
final http.Client stoppedOllamaServer = MockClient((_) => throw ollamaRefused);

/// A catalog of the models in [pulled], asking no Ollama: it resolves
/// the [preferred] model when pulled, else the first one pulled.
class FakeModelCatalog extends OllamaModelCatalog {
  /// Creates the catalog, no model pulled yet.
  FakeModelCatalog() : super(stoppedOllamaServer);

  /// The models downloaded, by tag.
  final Set<String> pulled = {};

  /// The model the last [resolveModel] picked, null before it ran.
  String? _resolved;

  @override
  Set<String> get downloaded => pulled;

  @override
  String get model => _resolved ?? preferred;

  @override
  bool get isFallbackModel => model != preferred;

  @override
  Future<String?> resolveModel({AiCancelToken? cancel}) async =>
      _resolved = pulled.contains(preferred) ? preferred : pulled.firstOrNull;
}

/// An Ollama setup found ready, without checking the machine, recording
/// the models picked instead of downloading them.
class ReadyOllamaStatus extends OllamaStatusNotifier {
  /// Tags of the models picked, in order, across every instance: the
  /// provider builds its own.
  static final List<String> picked = [];

  @override
  Future<OllamaStep> build() async => OllamaStep.ready;

  @override
  Future<String?> use(String tag) async {
    picked.add(tag);
    return null;
  }
}

/// An Ollama setup driven by flags, running nothing: its actions complete
/// the step they fix, each model they download landing in [downloaded].
class FakeOllamaInstaller extends OllamaInstaller {
  /// An Ollama [installed] and [running] or not, its downloads landing in
  /// [downloaded] when given, such as a fake catalog's models.
  FakeOllamaInstaller({
    this.installed = false,
    this.running = false,
    Set<String>? downloaded,
  }) : downloaded = downloaded ?? {},
       super(const ProcessRunner(), stoppedOllamaServer);

  /// Whether Ollama is installed.
  bool installed;

  /// Whether Ollama's server runs.
  bool running;

  /// The models downloaded, by tag.
  final Set<String> downloaded;

  /// How many times Ollama was installed.
  int installs = 0;

  /// The models [downloadModel] downloaded, by tag, in order.
  final List<String> pulls = [];

  @override
  Future<void> install(String model) async {
    installs++;
    installed = true;
    downloaded.add(model);
  }

  @override
  Future<void> downloadModel(String model) async {
    pulls.add(model);
    downloaded.add(model);
  }

  @override
  Future<bool> isInstalled() async => installed;

  @override
  Future<bool> isRunning() async => running;

  @override
  Future<void> start() async => running = true;
}
