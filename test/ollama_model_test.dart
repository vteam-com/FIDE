import 'package:fide/models/local_model.dart';
import 'package:fide/models/ollama_model.dart';
import 'package:fide/providers/ollama_model_provider.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ollama.dart';
import 'notifier_container.dart';

/// Tag of the model picked by default.
final String _mimo = LocalModel.defaultModel.tag;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('names an offered model by its label, a fallback as standing in', () {
    final preferred = OllamaModel(
      name: _mimo,
      isFallback: false,
      preferred: _mimo,
      downloaded: {_mimo},
    );
    final fallback = OllamaModel(
      name: 'llama3',
      isFallback: true,
      preferred: _mimo,
      downloaded: const {'llama3'},
    );

    expect(preferred.label, LocalModel.mimo.label);
    expect(fallback.label, 'llama3 (${LocalModel.mimo.label} not available)');
    expect(
      preferred,
      OllamaModel(
        name: _mimo,
        isFallback: false,
        preferred: _mimo,
        downloaded: {_mimo},
      ),
    );
    expect(preferred.hashCode, isNot(fallback.hashCode));
  });

  test('the provider follows the model each setup check resolves', () async {
    final ai = FakeModelCatalog()..pulled.add(_mimo);
    final container = testContainer(
      overrides: [
        ollamaModelCatalogProvider.overrideWithValue(ai),
        ollamaInstallerProvider.overrideWithValue(
          FakeOllamaInstaller(installed: true, running: true),
        ),
      ],
    );
    container.listen(ollamaModelProvider, (_, _) {});

    await container.read(ollamaStatusProvider.future);
    expect(container.read(ollamaModelProvider).name, _mimo);
    expect(container.read(ollamaModelProvider).preferred, _mimo);

    ai.pulled
      ..clear()
      ..add('llama3');
    container.invalidate(ollamaStatusProvider);
    await container.read(ollamaStatusProvider.future);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(ollamaModelProvider).isFallback, isTrue);
    expect(container.read(ollamaModelProvider).downloaded, {'llama3'});
  });
}
