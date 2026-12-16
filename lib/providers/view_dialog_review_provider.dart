import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/services/view_dialog_analyzer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [ViewDialogAnalyzer] behind [viewDialogReviewProvider];
/// override in tests to fake the review.
final viewDialogAnalyzerProvider = Provider<ViewDialogAnalyzer>(
  (_) => const ViewDialogAnalyzer(),
);

/// What the Analyzer tab's Dialogs in Views review shows for the open
/// project, resolved: reviewed again once saves pause, one review at a
/// time, off the UI thread, and kept while other tabs show; null without
/// a project. Read from the code the open project's
/// [referenceFinderProvider] keeps resolved, so a review resolves only
/// what the saves changed.
final viewDialogReviewProvider = projectAnalysisProvider<ViewDialogReview>((
  ref,
  projectPath,
) {
  final analyzer = ref.watch(viewDialogAnalyzerProvider);
  final runner = ref.watch(referenceFinderProvider);
  return () => analyzer.review(projectPath, runner!);
});
