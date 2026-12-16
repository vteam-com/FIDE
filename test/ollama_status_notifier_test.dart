import 'dart:async';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/models/ollama_step.dart';
import 'package:fide/providers/local_model_notifier.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/ollama_client.dart';
import 'package:fide/services/ollama_installer.dart';
import 'package:fide/services/ollama_model_catalog.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';

/// An Ollama setup driven by flags; its actions complete the step they fix.
class _FakeInstaller extends OllamaInstaller {
  bool installed = false;
  bool running = false;
  final _FakeAi ai;
  int installs = 0;

  /// The models downloaded, by tag, in order.
  final List<String> pulls = [];

  _FakeInstaller(this.ai) : super(const ProcessRunner());

  @override
  Future<void> install(String model) async {
    installs++;
    installed = true;
    ai.pulled.add(model);
  }

  @override
  Future<void> downloadModel(String model) async {
    pulls.add(model);
    ai.pulled.add(model);
  }

  @override
  Future<bool> isInstalled() async => installed;

  @override
  Future<bool> isRunning() async => running;

  @override
  Future<void> start() async => running = true;
}

/// An Ollama client whose downloaded models are set by the test; it
/// resolves the preferred one when downloaded, else any.
class _FakeAi extends OllamaModelCatalog {
  _FakeAi() : super(http.Client());

  /// The models downloaded, by tag.
  final Set<String> pulled = {};

  @override
  Set<String> get downloaded => pulled;

  @override
  Future<String?> resolveModel({AiCancelToken? cancel}) async =>
      pulled.contains(preferred) ? preferred : pulled.firstOrNull;
}

/// An Ollama client whose server starts the test tells.
class _FakeClient extends OllamaClient {
  _FakeClient() : super(http.Client());

  /// The server starts [serverStarts] tells.
  final StreamController<void> starts = StreamController<void>.broadcast(
    sync: true,
  );

  @override
  Stream<void> get serverStarts => starts.stream;
}

void main() {
  late _FakeAi ai;
  late _FakeClient client;
  late _FakeInstaller installer;
  late ProviderContainer container;

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ai = _FakeAi();
    client = _FakeClient();
    installer = _FakeInstaller(ai);
    container = ProviderContainer(
      overrides: [
        ollamaModelCatalogProvider.overrideWithValue(ai),
        ollamaClientProvider.overrideWithValue(client),
        ollamaInstallerProvider.overrideWithValue(installer),
        // A 16 GB computer, defaulting to the lightest model
        systemMemoryGbProvider.overrideWithValue(
          const AsyncData(AppMetric.aiSmallModelMinMemoryGb),
        ),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('reports the first missing piece of the setup', () async {
    expect(
      await container.read(ollamaStatusProvider.future),
      OllamaStep.notInstalled,
    );

    installer
      ..installed = true
      ..running = true;
    container.invalidate(ollamaStatusProvider);
    expect(
      await container.read(ollamaStatusProvider.future),
      OllamaStep.noModel,
    );
  });

  test('fix runs the step, shows it in progress, then checks again', () async {
    await container.read(ollamaStatusProvider.future);
    final steps = <OllamaStep?>[];
    final running = <bool>[];
    container
      ..listen(
        ollamaStatusProvider,
        (_, next) => steps.add(next.value),
        fireImmediately: false,
      )
      ..listen(
        ollamaSetupRunningProvider,
        (_, next) => running.add(next),
        fireImmediately: false,
      );

    final done = await container.read(ollamaStatusProvider.notifier).fix();

    expect(installer.installs, 1);
    expect(ai.pulled, {LocalModel.defaultModel.tag});
    expect(done, contains('installed'));
    expect(steps, [OllamaStep.notRunning]);
    expect(running, [true, false]);

    await container.read(ollamaStatusProvider.notifier).fix();
    expect(container.read(ollamaStatusProvider).value, OllamaStep.ready);
    expect(await container.read(ollamaStatusProvider.notifier).fix(), isNull);
  });

  test('a computer with room for Qwen3 Coder starts on it', () {
    final app = ProviderContainer(
      overrides: [
        systemMemoryGbProvider.overrideWithValue(const AsyncData(48)),
      ],
    );
    addTearDown(app.dispose);

    expect(app.read(localModelProvider), LocalModel.qwenCoder.tag);
  });

  test('the memory read late picks the model, a saved pick winning', () async {
    for (final (saved, expected) in [
      (null, LocalModel.qwenCoder.tag),
      ('llama3:8b', 'llama3:8b'),
    ]) {
      SharedPreferences.setMockInitialValues({PrefKeys.localModel: ?saved});
      final memory = Completer<int?>();
      final app = ProviderContainer(
        overrides: [systemMemoryGbProvider.overrideWith((_) => memory.future)],
      );
      addTearDown(app.dispose);
      // Unknown memory until read: the lightest model
      expect(app.read(localModelProvider), LocalModel.defaultModel.tag);

      final loading = app.read(localModelProvider.notifier).load();
      memory.complete(48);
      await loading;

      expect(app.read(localModelProvider), expected);
    }
  });

  test('the client prefers the model picked', () async {
    final app = ProviderContainer(
      overrides: [
        ollamaInstallerProvider.overrideWithValue(installer),
        systemMemoryGbProvider.overrideWithValue(
          const AsyncData(AppMetric.aiSmallModelMinMemoryGb),
        ),
      ],
    );
    addTearDown(app.dispose);
    final models = app.read(ollamaModelCatalogProvider);
    expect(models.preferred, LocalModel.defaultModel.tag);

    await app
        .read(localModelProvider.notifier)
        .select(LocalModel.qwenCoder.tag);

    expect(models.preferred, LocalModel.qwenCoder.tag);
  });

  test('the setup is checked again once the client started Ollama', () async {
    installer.installed = true;
    ai.pulled.add(LocalModel.defaultModel.tag);
    container.listen(ollamaStatusProvider, (_, _) {});
    expect(
      await container.read(ollamaStatusProvider.future),
      OllamaStep.notRunning,
    );

    installer.running = true;
    client.starts.add(null);

    expect(await container.read(ollamaStatusProvider.future), OllamaStep.ready);
  });

  test('use downloads the model picked when Ollama runs without it', () async {
    installer
      ..installed = true
      ..running = true;
    ai.pulled.add(LocalModel.qwenCoder.tag);
    container.listen(ollamaStatusProvider, (_, _) {});
    await container.read(ollamaStatusProvider.future);

    final done = await container
        .read(ollamaStatusProvider.notifier)
        .use(LocalModel.qwen38.tag);

    expect(done, '${LocalModel.qwen38.label} downloaded.');
    expect(installer.pulls, [LocalModel.qwen38.tag]);
    expect(container.read(localModelProvider), LocalModel.qwen38.tag);
    expect(container.read(ollamaStatusProvider).value, OllamaStep.ready);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.localModel), LocalModel.qwen38.tag);
  });

  test('use only picks a model downloaded, or with Ollama off', () async {
    container.listen(ollamaStatusProvider, (_, _) {});
    await container.read(ollamaStatusProvider.future);
    final notifier = container.read(ollamaStatusProvider.notifier);

    // Not installed: the install downloads the model picked
    expect(await notifier.use(LocalModel.qwen38.tag), isNull);
    expect(container.read(localModelProvider), LocalModel.qwen38.tag);

    installer
      ..installed = true
      ..running = true;
    ai.pulled.add(LocalModel.qwenCoder.tag);
    container.invalidate(ollamaStatusProvider);
    await container.read(ollamaStatusProvider.future);

    expect(await notifier.use(LocalModel.qwenCoder.tag), isNull);
    expect(installer.pulls, isEmpty);
    expect(container.read(localModelProvider), LocalModel.qwenCoder.tag);
  });

  test(
    'a model saved by name, as earlier versions did, reads as its tag',
    () async {
      SharedPreferences.setMockInitialValues({
        PrefKeys.localModel: LocalModel.qwenCoder.name,
      });
      final (notifier, model) = notifierOf(localModelProvider);

      await notifier.load();

      expect(model(), LocalModel.qwenCoder.tag);
    },
  );

  test('any downloaded model can be picked, saved by its tag', () async {
    SharedPreferences.setMockInitialValues({});
    final (notifier, model) = notifierOf(localModelProvider);

    await notifier.select('llama3:8b');

    expect(model(), 'llama3:8b');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.localModel), 'llama3:8b');
  });
}
