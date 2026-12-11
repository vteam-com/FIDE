import 'dart:isolate';

import 'package:fide/models/file_layout_review.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/services/file_layout_analyzer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [FileLayoutAnalyzer] behind [fileLayoutReviewProvider];
/// override in tests to fake the review.
final fileLayoutAnalyzerProvider = Provider<FileLayoutAnalyzer>(
  (_) => const FileLayoutAnalyzer(),
);

/// What the Analyzer tab's File Layout review shows for the open project:
/// reviewed again once saves pause, one review at a time, off the UI
/// thread, and kept while other tabs show; null without a project.
final fileLayoutReviewProvider = projectAnalysisProvider<FileLayoutReview>((
  ref,
  projectPath,
) {
  final analyzer = ref.watch(fileLayoutAnalyzerProvider);
  return () => Isolate.run(() => analyzer.analyze(projectPath));
});
