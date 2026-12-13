import 'package:fide/constants/constants.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Recently opened project folders, newest first; see [MruFoldersNotifier].
final mruFoldersProvider = NotifierProvider<MruFoldersNotifier, List<String>>(
  MruFoldersNotifier.new,
);

/// The recent project folders that exist, recomputed only when the list
/// changes rather than on every build that shows them.
final accessibleMruFoldersProvider = Provider<Set<String>>(
  (ref) => {
    for (final folder in ref.watch(mruFoldersProvider))
      if (ref.read(fileEntryServiceProvider).folderExists(folder)) folder,
  },
);

/// Recently opened project folders, newest first, persisted to preferences.
///
/// The only writer of [PrefKeys.mruFolders]; every screen that lists or
/// edits recent projects goes through it.
class MruFoldersNotifier extends PersistedNotifier<List<String>> {
  /// Starts with no folder; call [load] to restore the saved ones, dropping
  /// the folders [fileEntryServiceProvider] no longer finds.
  @override
  List<String> initialValue() => const [];

  /// The saved folders that exist, normalized as projects load, each
  /// once: a path saved with a trailing slash is the same folder.
  @override
  List<String> read(SharedPreferences prefs) =>
      (prefs.getStringList(PrefKeys.mruFolders) ?? const [])
          .map(p.normalize)
          .where(ref.read(fileEntryServiceProvider).folderExists)
          .toSet()
          .toList();

  /// Removes [path] from the list.
  Future<void> remove(String path) =>
      persist(state.where((folder) => folder != path).toList());

  /// Moves [path] to the front, keeping at most `AppMetric.mruFolderLimit`.
  Future<void> touch(String path) => persist(
    [
      path,
      ...state.where((folder) => folder != path),
    ].take(AppMetric.mruFolderLimit).toList(),
  );

  @override
  Future<void> write(SharedPreferences prefs, List<String> folders) =>
      prefs.setStringList(PrefKeys.mruFolders, folders);
}
