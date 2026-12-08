import 'package:fide/models/analyzer_review.dart';
import 'package:fide/models/file_layout_review.dart';
import 'package:fide/models/repeated_settings_review.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/panels/right/file_layout_list.dart';
import 'package:fide/panels/right/repeated_settings_list.dart';
import 'package:fide/panels/right/view_dialog_list.dart';
import 'package:fide/providers/analyzer_review_notifier.dart';
import 'package:fide/providers/analyzer_tab_providers.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/file_layout_review_provider.dart';
import 'package:fide/providers/repeated_settings_review_provider.dart';
import 'package:fide/providers/view_dialog_review_provider.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Analyzer tab: one of the open project's refactoring reviews,
/// picked in its header, each with the deterministic changes code can
/// make: the File Layout, the files outside the folder their kind belongs
/// in, moved there with Move; the Repeated Widget Settings, the widget
/// settings it writes more than once, removed with Fix; the Dialogs in
/// Views, the dialogs its views build themselves.
class AnalyzerPanel extends ConsumerStatefulWidget {
  /// Creates the reviews of the open project.
  const AnalyzerPanel({super.key});

  @override
  ConsumerState<AnalyzerPanel> createState() => _AnalyzerPanelState();
}

class _AnalyzerPanelState extends ConsumerState<AnalyzerPanel> {
  /// Hover text of the button copying the review's findings.
  static const String copyTooltip = 'Copy Findings as Markdown';

  /// Shown once the findings are copied.
  static const String copiedConfirmation = 'Findings copied as Markdown';

  @override
  void initState() {
    super.initState();
    ref.read(analyzerReviewProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    final projectPath = ref.watch(currentProjectPathProvider);
    if (projectPath == null) return const NoProjectPlaceholder();
    return switch (ref.watch(analyzerReviewProvider)) {
      AnalyzerReview.layout => _review<FileLayoutReview>(
        AnalyzerReview.layout,
        fileLayoutReviewProvider,
        loadingMessage: 'Placing the files of lib…',
        markdown: (review) => review.moves.isEmpty ? null : review.markdown,
        builder: (review) =>
            FileLayoutList(projectPath: projectPath, review: review),
      ),
      AnalyzerReview.repeated => _review<RepeatedSettingsReview>(
        AnalyzerReview.repeated,
        repeatedSettingsReviewProvider,
        loadingMessage: 'Comparing the widgets of lib…',
        markdown: (review) => review.findings.isEmpty ? null : review.markdown,
        builder: (review) =>
            RepeatedSettingsList(projectPath: projectPath, review: review),
      ),
      AnalyzerReview.dialogs => _review<ViewDialogReview>(
        AnalyzerReview.dialogs,
        viewDialogReviewProvider,
        loadingMessage: 'Reading the views of lib…',
        markdown: (review) => review.dialogs.isEmpty ? null : review.markdown,
        builder: (review) =>
            ViewDialogList(projectPath: projectPath, review: review),
      ),
    };
  }

  /// The tab showing [shown], its review read from [provider]: the
  /// reviews as sub-tabs atop, each with its count, Copy and Refresh, then
  /// what [builder] makes of it, or [loadingMessage] before the first
  /// result, the tab's ring showing it running; Copy Findings copies
  /// what [markdown] writes of it, offered when that is not null.
  Widget _review<T extends Object>(
    AnalyzerReview shown,
    FutureProvider<T?> provider, {
    required String loadingMessage,
    required String? Function(T review) markdown,
    required Widget Function(T review) builder,
  }) {
    final analysis = ref.watch(provider);
    final review = analysis.value;
    final counts = ref.watch(analyzerReviewCountsProvider);
    final findings = review == null ? null : markdown(review);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubTabBar<AnalyzerReview>(
          values: AnalyzerReview.values,
          selected: shown,
          // Each review's count, as the tab's badge sums them
          count: (choice) => counts[choice] ?? 0,
          onSelected: ref.read(analyzerReviewProvider.notifier).select,
          actions: [
            if (findings != null)
              CopyButton(
                text: findings,
                tooltip: copyTooltip,
                confirmation: copiedConfirmation,
              ),
            // The Analyzer tab's ring shows the review running
            RefreshButton(
              onPressed: analysis.isLoading
                  ? null
                  : () => ref.invalidate(provider),
            ),
          ],
        ),
        Expanded(
          child: ProjectAnalysisView<T?>(
            analysis: analysis,
            loadingMessage: loadingMessage,
            // The Analyzer tab rings meanwhile
            isRinged: true,
            builder: (review) =>
                review == null ? const SizedBox.shrink() : builder(review),
          ),
        ),
      ],
    );
  }
}
