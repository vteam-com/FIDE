import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A container with [overrides], disposed when the current test ends.
ProviderContainer testContainer({List<Override> overrides = const []}) {
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  return container;
}

/// A [testContainer] with [overrides], reading [prefs] (by default the
/// preferences mocked when they are first read).
ProviderContainer prefsContainer({
  Future<SharedPreferences>? prefs,
  List<Override> overrides = const [],
}) => testContainer(
  overrides: [
    sharedPreferencesProvider.overrideWith(
      (_) => prefs ?? SharedPreferences.getInstance(),
    ),
    ...overrides,
  ],
);

/// The notifier of [provider], built in a [prefsContainer] of its own, and
/// a reader of its state.
(N, T Function()) notifierOf<N extends Notifier<T>, T>(
  NotifierProvider<N, T> provider, {
  Future<SharedPreferences>? prefs,
  List<Override> overrides = const [],
}) {
  final container = prefsContainer(prefs: prefs, overrides: overrides);
  return (container.read(provider.notifier), () => container.read(provider));
}

/// The open documents of a [prefsContainer] of their own, with
/// [overrides], reading and writing files with [reader] (the disk by
/// default), and that container, to listen to them.
(OpenDocumentsNotifier, ProviderContainer) openDocumentsOf({
  FileContentReader reader = const FileContentReader(),
  List<Override> overrides = const [],
}) {
  final container = prefsContainer(
    overrides: [
      fileContentReaderProvider.overrideWithValue(reader),
      ...overrides,
    ],
  );
  return (container.read(openDocumentsProvider.notifier), container);
}

/// Open documents recording each set of files [reloadWritten] is given,
/// without reading them.
class ReloadRecordingDocuments extends OpenDocumentsNotifier {
  /// Each set of files reloaded, in order.
  final List<Iterable<String>> reloaded = [];

  @override
  Future<void> reloadWritten(Iterable<String> filePaths) async =>
      reloaded.add(filePaths);
}

/// An editor saving the showing document from the content the documents
/// recorded, through the notifier, as the real one does with no editor
/// showing it; counting its saves.
class DocumentSavingEditor extends ActiveEditor {
  /// The documents saved.
  late OpenDocumentsNotifier documents;

  /// How many times it saved.
  int saves = 0;

  @override
  Future<void> save() async {
    saves++;
    final active = documents.state.active!;
    await documents.save(active.filePath, active.content);
  }
}
