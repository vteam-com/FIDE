import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What a view shows of [analysis], built from fCheck's analysis of the
/// open project: [builder]'s widget once analyzed, still showing the last
/// result while it re-analyzes (its `RefreshButton` spins), a
/// [LoadingPlaceholder] before the first one (just its message when
/// [isRinged]), and the error when the analysis failed.
class ProjectAnalysisView<T> extends StatelessWidget {
  /// Creates the view of [analysis].
  const ProjectAnalysisView({
    super.key,
    required this.analysis,
    required this.builder,
    this.loadingMessage = AppStrings.analyzingProjectWithFCheck,
    this.isRinged = false,
    this.failedAction = AppStrings.analyzeTheProject,
  });

  /// The analysis, or what the view derives from it.
  final AsyncValue<T> analysis;

  /// Builds the view of the analyzed value.
  final Widget Function(T value) builder;

  /// What the view failed to do when the analysis fails, such as
  /// `check the packages`.
  final String failedAction;

  /// Whether a ring already shows the analysis running before the first
  /// result, such as the panel's tab or a `RefreshButton` in its header:
  /// the loading message then shows without the bar.
  final bool isRinged;

  /// Shown before the first result, under the busy bar unless
  /// [isRinged].
  final String loadingMessage;

  @override
  Widget build(BuildContext context) {
    return analysis.when(
      skipLoadingOnReload: true,
      data: builder,
      loading: () => isRinged
          ? EmptyState(message: loadingMessage)
          : LoadingPlaceholder(message: loadingMessage),
      error: (error, _) =>
          EmptyState.error(message: ReadableError.failed(failedAction, error)),
    );
  }
}
