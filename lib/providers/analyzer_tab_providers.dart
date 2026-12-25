import 'package:fide/models/analyzer_review.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/file_layout_review_provider.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/repeated_settings_review_provider.dart';
import 'package:fide/providers/view_dialog_review_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// The project-relative paths of the files the File Layout review moves,
/// in order, without starting it: none until it has run.
final _layoutPathsProvider = follow(
  fileLayoutReviewProvider,
  (review) => [
    for (final move in [...?review.value?.moves]) move.path,
  ],
  none: const <String>[],
);

/// The project-relative paths of each repeated setting the Repeated
/// Widget Settings review found, every place of a finding listed, in
/// order, without starting it: none until it has run.
final _repeatedPathsProvider = follow(
  repeatedSettingsReviewProvider,
  (review) => [
    for (final finding in [...?review.value?.findings])
      {
        for (final variant in finding.variants)
          for (final place in variant.locations) place.location.path,
      },
  ],
  none: const <Set<String>>[],
);

/// The project-relative paths of the dialogs the Dialogs in Views review
/// found, in order, without starting it: none until it has run.
final _dialogPathsProvider = follow(
  viewDialogReviewProvider,
  (review) => [
    for (final dialog in [...?review.value?.dialogs]) dialog.location.path,
  ],
  none: const <String>[],
);

/// How many files the File Layout review can move, as its list counts
/// them, without starting it: none until it has run.
final _layoutMovableProvider = follow(
  fileLayoutReviewProvider,
  (review) => [...?review.value?.moves].where((move) => move.canMove).length,
  none: 0,
);

/// How many dialogs the Dialogs in Views review can extract, as its list
/// counts them, without starting it: none until it has run.
final _dialogsExtractableProvider = follow(
  viewDialogReviewProvider,
  (review) =>
      [...?review.value?.dialogs].where((dialog) => dialog.canExtract).length,
  none: 0,
);

/// The Analyzer tab's reviews, which its icon's ring follows and the
/// badges' start runs.
final List<ProviderBase<AsyncValue<Object?>>> analyzerReviewSources = [
  fileLayoutReviewProvider,
  repeatedSettingsReviewProvider,
  viewDialogReviewProvider,
];

/// Whether any of the Analyzer tab's reviews runs. The tab rings its
/// icon meanwhile, so it shows from the other tabs, never starting a
/// review itself.
final analyzerBusyProvider = followAnyLoading(analyzerReviewSources);

/// How many changes each of the Analyzer tab's reviews offers, as its
/// list counts them, badging its button in the tab's review picker: the
/// findings it can't change, folded in its list, aren't counted, as
/// nothing there waits on the user; zero for a review not run yet,
/// never starting one.
final analyzerReviewCountsProvider = Provider<Map<AnalyzerReview, int>>(
  (ref) => {
    AnalyzerReview.layout: ref.watch(_layoutMovableProvider),
    AnalyzerReview.repeated: ref.watch(_repeatedPathsProvider).length,
    AnalyzerReview.dialogs: ref.watch(_dialogsExtractableProvider),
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
