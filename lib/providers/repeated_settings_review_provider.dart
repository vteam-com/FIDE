import 'package:fide/models/repeated_settings_review.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/services/repeated_settings_analyzer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [RepeatedSettingsAnalyzer] behind [repeatedSettingsReviewProvider]; override in
/// tests to fake the review.
final repeatedSettingsAnalyzerProvider = Provider<RepeatedSettingsAnalyzer>(
  (_) => const RepeatedSettingsAnalyzer(),
);

/// What the Analyzer tab's Repeated Widget Settings review shows for the open project:
/// reviewed again once saves pause while the tab shows it, one review at
/// a time, and kept while other tabs do; null without a project. Read
/// from the code the open project's [referenceFinderProvider] keeps
/// resolved, so a review resolves only what the saves changed.
final repeatedSettingsReviewProvider =
    projectAnalysisProvider<RepeatedSettingsReview>((ref, projectPath) {
      final analyzer = ref.watch(repeatedSettingsAnalyzerProvider);
      final runner = ref.watch(referenceFinderProvider);
      return () => analyzer.review(projectPath, runner!);
    });
