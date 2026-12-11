import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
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
/// a project.
final viewDialogReviewProvider = projectAnalysisProvider<ViewDialogReview>((
  ref,
  projectPath,
) {
  final analyzer = ref.watch(viewDialogAnalyzerProvider);
  return () async =>
      analyzer.review(projectPath, await requireDartSdkPath(ref));
});
