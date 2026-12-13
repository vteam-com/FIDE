/// The providers of the services reading, watching, searching and sorting the
/// project's file tree.
library;

import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/services/asset_categorizer.dart';
import 'package:fide/services/file_mover.dart';
import 'package:fide/services/file_system_watcher.dart';
import 'package:fide/services/font_file_loader.dart';
import 'package:fide/services/project_categorizer.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:fide/services/project_search_service.dart';
import 'package:fide/services/project_service.dart';
import 'package:fide/services/project_tree_reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [FileMover] the File Layout review moves files with,
/// reading them as the editor does.
final fileMoverProvider = Provider<FileMover>(
  (ref) => FileMover(
    reader: ref.watch(fileContentReaderProvider),
    listDartFiles: ref.watch(projectFileWalkerProvider).dartFiles,
  ),
);

/// Provides how `ProjectService` loads a project's file tree; tests override
/// it with [loadProjectTreeInline].
final projectTreeLoaderProvider = Provider<ProjectTreeLoader>(
  (_) => loadProjectTreeInIsolate,
);

/// Provides the [ProjectTreeReader] panels and the watcher read folders
/// with.
final projectTreeReaderProvider = Provider<ProjectTreeReader>(
  (_) => const ProjectTreeReader(),
);

/// Provides the [ProjectSearchService] behind the Search panel.
final projectSearchServiceProvider = Provider<ProjectSearchService>(
  (ref) => ProjectSearchService(reader: ref.watch(fileContentReaderProvider)),
);

/// Provides the [ProjectCategorizer] behind the Organized view.
final projectCategorizerProvider = Provider<ProjectCategorizer>(
  (ref) => ProjectCategorizer(
    ref.watch(projectTreeReaderProvider),
    ref.watch(assetCategorizerProvider),
    contents: ref.watch(fileContentReaderProvider),
    entries: ref.watch(fileEntryServiceProvider),
  ),
);

/// Provides the [FontFileLoader] the font preview registers font files
/// with, keeping the families registered for the whole session.
final fontFileLoaderProvider = Provider<FontFileLoader>(
  (ref) => FontFileLoader(
    reader: ref.watch(fileContentReaderProvider),
    entries: ref.watch(fileEntryServiceProvider),
  ),
);

/// Provides the [AssetCategorizer] grouping the Organized view's assets.
final assetCategorizerProvider = Provider<AssetCategorizer>(
  (ref) => AssetCategorizer(
    ref.watch(projectTreeReaderProvider),
    ref.watch(projectConfigReaderProvider),
  ),
);

/// Provides the [FileSystemWatcher] used for incremental project tree updates.
final fileSystemWatcherProvider = Provider<FileSystemWatcher>((ref) {
  final watcher = FileSystemWatcher(
    reader: ref.watch(projectTreeReaderProvider),
  );
  ref.onDispose(watcher.dispose);
  return watcher;
});

/// Provides the [ProjectFileStore] of the project at a root, which the AI
/// agent and the links of its replies read the project through.
final projectFileStoreProvider = Provider.family<ProjectFileStore, String>(
  (ref, root) => ProjectFileStore(
    root,
    reader: ref.watch(fileContentReaderProvider),
    searcher: ref.watch(projectSearchServiceProvider),
    walker: ref.watch(projectFileWalkerProvider),
  ),
);
