import 'package:fide/constants/constants.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Ollama tag of the local model picked in the AI panel, persisted;
/// see [LocalModelNotifier].
final localModelProvider = NotifierProvider<LocalModelNotifier, String>(
  LocalModelNotifier.new,
);

/// The local model the AI answers with, by Ollama tag: one FIDE
/// recommends ([LocalModel]) or any other downloaded, picked in the AI
/// panel's footer and persisted to preferences.
class LocalModelNotifier extends PersistedNotifier<String> {
  /// Starts at [LocalModel.defaultModel] until built; call [load] to
  /// restore the saved choice.
  LocalModelNotifier() : super(LocalModel.defaultModel.tag);

  /// The model for the computer's memory ([LocalModel.forMemory]) until
  /// [load] restores the one picked: Qwen3 Coder on 32 GB or more, as
  /// MiMo, made for 16 GB, is less reliable at multi-file edits.
  @override
  String build() {
    super.build();
    return LocalModel.forMemory(ref.watch(systemMemoryGbProvider)).tag;
  }

  /// The saved tag; a [LocalModel] name, as earlier versions saved, reads
  /// as its tag.
  @override
  String? read(SharedPreferences prefs) {
    final saved = prefs.getString(PrefKeys.localModel);
    if (saved == null || saved.isEmpty) return null;
    return LocalModel.values
            .where((model) => model.name == saved)
            .firstOrNull
            ?.tag ??
        saved;
  }

  /// Makes [tag] the model picked, saved for the next launch.
  Future<void> select(String tag) => persist(tag);

  @override
  Future<void> write(SharedPreferences prefs, String value) =>
      prefs.setString(PrefKeys.localModel, value);
}
