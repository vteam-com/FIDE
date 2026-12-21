import 'package:fide/models/ollama_step.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/services/ollama_installer.dart';
import 'package:fide/services/process_runner.dart';
import 'package:http/testing.dart';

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
       super(
         const ProcessRunner(),
         MockClient((_) => throw UnsupportedError('no Ollama server')),
       );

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
