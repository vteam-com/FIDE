import 'package:fide/constants/constants.dart';
import 'package:fide/models/folder_view.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which view the Explorer tab shows, persisted; see [FolderViewNotifier].
final folderViewProvider = NotifierProvider<FolderViewNotifier, FolderView>(
  FolderViewNotifier.new,
);

/// The Explorer tab's Folders, Organized or Layers choice, persisted to preferences.
class FolderViewNotifier extends PersistedEnumNotifier<FolderView> {
  /// Starts on the folders as on disk; call [load] to restore the saved
  /// choice.
  FolderViewNotifier()
    : super(FolderView.tree, PrefKeys.folderView, FolderView.values);
}
