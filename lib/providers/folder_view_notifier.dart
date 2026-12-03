import 'package:fide/constants/constants.dart';
import 'package:fide/models/folder_view.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which view the Folder tab shows, persisted; see [FolderViewNotifier].
final folderViewProvider =
    StateNotifierProvider<FolderViewNotifier, FolderView>(
      (ref) => FolderViewNotifier(ref.watch(sharedPreferencesProvider.future)),
    );

/// The Folder tab's Folders or Layers choice, persisted to preferences.
class FolderViewNotifier extends PersistedEnumNotifier<FolderView> {
  /// Starts on the folders as on disk; call [load] to restore the saved
  /// choice.
  FolderViewNotifier(Future<SharedPreferences> prefs)
    : super(prefs, FolderView.tree, PrefKeys.folderView, FolderView.values);
}
