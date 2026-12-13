import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/project_persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The files the open project showed last in the editor; see
/// [RecentFilesNotifier].
final recentFilesProvider = NotifierProvider<RecentFilesNotifier, List<String>>(
  RecentFilesNotifier.new,
);

/// The absolute paths of the files the open project showed last in the
/// editor, the most recent first, at most [AppMetric.recentFilesLimit],
/// kept per project, so the Info tab lists them while nothing is
/// selected, the next launch too.
class RecentFilesNotifier extends ProjectPersistedNotifier<List<String>> {
  /// Starts with no file, then those saved for the current project.
  RecentFilesNotifier() : super(const [], PrefKeys.recentFilesPrefix);

  /// The saved paths of the files still on disk, as one deleted or moved
  /// since can't be shown again.
  @override
  List<String> fromJson(Object? json) => [
    for (final path in (json as List<dynamic>).cast<String>())
      if (File(path).existsSync()) path,
  ];

  /// Records that the editor showed the file at [path], first of the
  /// list. Waits for the saved list to load first, so it is kept, not
  /// saved over with this file alone.
  Future<void> visit(String path) async {
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    await loaded;
    if (!built.mounted) return;
    await persist(
      [
        path,
        ...state.where((recent) => recent != path),
      ].take(AppMetric.recentFilesLimit).toList(),
    );
  }

  @override
  Object? toJson(List<String> value) => value;
}
