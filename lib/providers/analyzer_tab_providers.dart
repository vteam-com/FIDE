import 'package:fide/models/analyzer_review.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/file_layout_review_provider.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/repeated_settings_review_provider.dart';
import 'package:fide/providers/view_dialog_review_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the File Layout review runs, without starting it.
final _layoutBusyProvider = followBusy(
  fileLayoutReviewProvider,
  (review) => review.isLoading,
);

/// The project-relative paths of the files the File Layout review moves,
/// in order, without starting it: none until it has run.
final _layoutPathsProvider = follow(
  fileLayoutReviewProvider,
  (review) => [for (final move in review.value?.moves ?? const []) move.path],
  none: const <String>[],
);

/// Whether the Repeated Widget Settings review runs, without starting it.
final _repeatedBusyProvider = followBusy(
  repeatedSettingsReviewProvider,
  (review) => review.isLoading,
);

/// The project-relative paths of each repeated setting the Repeated
/// Widget Settings review found, every place of a finding listed, in
/// order, without starting it: none until it has run.
final _repeatedPathsProvider = follow(
  repeatedSettingsReviewProvider,
  (review) => [
    for (final finding in review.value?.findings ?? const [])
      {
        for (final variant in finding.variants)
          for (final location in variant.locations) location.path,
      },
  ],
  none: const <Set<String>>[],
);

/// Whether the Dialogs in Views review runs, without starting it.
final _dialogsBusyProvider = followBusy(
  viewDialogReviewProvider,
  (review) => review.isLoading,
);

/// The project-relative paths of the dialogs the Dialogs in Views review
/// found, in order, without starting it: none until it has run.
final _dialogPathsProvider = follow(
  viewDialogReviewProvider,
  (review) => [
    for (final dialog in review.value?.dialogs ?? const []) dialog.path,
  ],
  none: const <String>[],
);

/// Whether any of the Analyzer tab's reviews runs. The tab rings its
/// icon meanwhile, so it shows from the other tabs, never starting a
/// review itself.
final analyzerBusyProvider = Provider<bool>(
  (ref) =>
      ref.watch(_layoutBusyProvider) ||
      ref.watch(_repeatedBusyProvider) ||
      ref.watch(_dialogsBusyProvider),
);

/// How many changes each of the Analyzer tab's reviews found, as its
/// header counts them, badging its button in the tab's review picker;
/// zero for a review not run yet, never starting one.
final analyzerReviewCountsProvider = Provider<Map<AnalyzerReview, int>>(
  (ref) => {
    AnalyzerReview.layout: ref.watch(_layoutPathsProvider).length,
    AnalyzerReview.repeated: ref.watch(_repeatedPathsProvider).length,
    AnalyzerReview.dialogs: ref.watch(_dialogPathsProvider).length,
  },
);

/// How many changes the Analyzer tab's reviews found, files to move,
/// repeated widget settings and dialogs in views together: the tab's
/// badge, the sum of [analyzerReviewCountsProvider]'s. Never starting a
/// review itself, it counts those the tab has run, kept current as they
/// run again once saves pause.
final analyzerFindingCountProvider = Provider<int>(
  (ref) => ref
      .watch(analyzerReviewCountsProvider)
      .values
      .fold(0, (sum, count) => sum + count),
);

/// The files of the open project the Analyzer tab's reviews list, by
/// absolute path, each with the first review listing it, in the tab's
/// order: what Reveal in FIDE Analyzer offers to show. Never starting a
/// review itself, it reads those the tab has run.
final analyzerFindingFilesProvider = Provider<Map<String, AnalyzerReview>>((
  ref,
) {
  final projectPath = ref.watch(currentProjectPathProvider);
  if (projectPath == null) return const {};
  final paths = ProjectPaths(projectPath);
  final listed = {
    AnalyzerReview.layout: ref.watch(_layoutPathsProvider),
    AnalyzerReview.repeated: ref
        .watch(_repeatedPathsProvider)
        .expand((places) => places),
    AnalyzerReview.dialogs: ref.watch(_dialogPathsProvider),
  };
  final files = <String, AnalyzerReview>{};
  for (final review in AnalyzerReview.values) {
    for (final path in listed[review]!) {
      files.putIfAbsent(paths.absoluteOf(path), () => review);
    }
  }
  return files;
});
