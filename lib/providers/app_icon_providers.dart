import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/recent_project_facts.dart';
import 'package:fide/providers/architecture_selection_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/app_icon_inspector.dart';
import 'package:fide/services/serial_runs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

final Logger _logger = Logger('AppIconProviders');

/// The app icon of the project at the given folder, or null without one;
/// looked up once per folder and kept, so the title bar and the recent
/// projects menu show it without touching the disk again.
final projectIconPathProvider = FutureProvider.family<String?, String>(
  (ref, projectPath) =>
      ref.read(buildArtifactsInspectorProvider).projectIconPath(projectPath),
);

/// Walks the recent projects to tell when each last changed, one at a
/// time: up to [AppMetric.mruFolderLimit] whole projects are read as the
/// title bar first shows, beside the project opening.
final _recentProjectWalksProvider = Provider<SerialRuns>((_) => SerialRuns());

/// What the recent projects menu tells of the project at the given folder
/// under its name ([RecentProjectFacts]); read once per folder and kept,
/// as its icon is, so the menu shows it without touching the disk again;
/// what can't be read is left unknown.
final recentProjectFactsProvider =
    FutureProvider.family<RecentProjectFacts, String>((ref, projectPath) async {
      try {
        return RecentProjectFacts(
          versionLabel:
              (await ref.read(projectConfigReaderProvider).pubspec(projectPath))
                  ?.versionLabel,
          lastModified: await ref
              .read(_recentProjectWalksProvider)
              .run<DateTime?>(
                () => ref
                    .read(projectFileWalkerProvider)
                    .lastModified(projectPath),
                isCurrent: () => true,
              ),
        );
      } on FileSystemException catch (error) {
        _logger.warning('Recent project $projectPath unreadable: $error');
        return RecentProjectFacts.unknown;
      }
    });

/// Provides the [AppIconInspector] behind [appIconReviewProvider]; override
/// in tests to fake the check.
final appIconInspectorProvider = Provider<AppIconInspector>(
  (_) => const AppIconInspector(),
);

/// The image the user picked to generate the open project's icons from;
/// null for the default. Forgotten when the project changes.
final appIconMasterChoiceProvider = settableProvider<String?>((ref) {
  ref.watch(currentProjectPathProvider);
  return null;
});

/// The app icon file picked in the App Icons view, as an absolute path,
/// whose details the Info tab shows while the view is open; null when
/// none is. Forgotten when the project changes.
final appIconSelectionProvider = settableProvider<String?>((ref) {
  ref.watch(currentProjectPathProvider);
  return null;
});

/// The file whose details the Info tab shows: the icon picked in the App
/// Icons view or the file selected in the Architecture view while it is
/// open, else the selected file; null when none is.
final detailedFilePathProvider = Provider<String?>(
  (ref) =>
      switch (ref.watch(centerViewProvider)) {
        CenterView.appIcons => ref.watch(appIconSelectionProvider),
        CenterView.architecture => ref.watch(architectureSelectionProvider),
        _ => null,
      } ??
      ref.watch(selectedFileProvider)?.path,
);

/// The image the open project's icons are generated from: the one the
/// user picked, else the fixer's default; null when there is none.
final appIconMasterProvider = FutureProvider<String?>((ref) {
  final projectPath = ref.watch(currentProjectPathProvider);
  final choice = ref.watch(appIconMasterChoiceProvider);
  if (projectPath == null || choice != null) return choice;
  return ref.read(appIconFixerProvider).defaultMasterPath(projectPath);
});
