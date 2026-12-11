import 'package:fide/constants/constants.dart';
import 'package:fide/models/analyzer_review.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which review the Analyzer tab shows, persisted; see
/// [AnalyzerReviewNotifier].
final analyzerReviewProvider =
    NotifierProvider<AnalyzerReviewNotifier, AnalyzerReview>(
      AnalyzerReviewNotifier.new,
    );

/// The Analyzer tab's choice of review, such as File Layout,
/// persisted to preferences.
class AnalyzerReviewNotifier extends PersistedEnumNotifier<AnalyzerReview> {
  /// Starts on the File Layout; call [load] to restore the saved choice.
  AnalyzerReviewNotifier()
    : super(
        AnalyzerReview.layout,
        PrefKeys.analyzerReview,
        AnalyzerReview.values,
      );
}
