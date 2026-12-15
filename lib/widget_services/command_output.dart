import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/output_fix.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The console of a [commandRunnerProvider] log, in an [OutputPanel]
/// shown once it has text: every line in the order it came, opening on
/// the errors of a failed run; the last failed build's errors
/// ([lastBuildErrorsProvider]) offer Fix with AI, which has the AI panel's
/// Fix Build edit the project until it builds; other errors, a failed
/// test's or an exception the running app threw, offer Fix Errors, which
/// sends them to the AI panel to fix their cause.
class CommandOutput extends ConsumerWidget {
  /// Creates the view of log [logKey], titled [title], whose errors come
  /// from [errorSource].
  const CommandOutput({
    super.key,
    required this.logKey,
    required this.errorSource,
    this.title = defaultTitle,
  });

  /// The title of an output shown among other sections.
  static const String defaultTitle = 'Output';

  /// The section's title.
  final String title;

  /// What the log's errors come from, for the AI: running the app, a test
  /// run.
  final String errorSource;

  /// Key of the log shown.
  final String logKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only this log's text: other logs and status changes don't rebuild it
    final (:text, :errorLines, :errors, :errorEntries, :failed) = ref.watch(
      commandRunnerProvider.select((runs) {
        final log = runs.logOf(logKey);
        return (
          text: log.text,
          errorLines: log.errorLines,
          errors: log.errors,
          errorEntries: log.errorEntries,
          failed: log.failed,
        );
      }),
    );
    // Fix Build sends the last failed build's errors: offered only when
    // they are the ones shown, not another platform's or a test run's
    final isLastBuildFailure = ref.watch(
      lastBuildErrorsProvider.select(
        (last) => last.isNotEmpty && last == errors,
      ),
    );
    if (text.isEmpty) return const SizedBox.shrink();
    return OutputPanel(
      title: title,
      isExpanded: true,
      text: text,
      errorLines: errorLines,
      failed: failed,
      onClear: () => ref.read(commandRunnerProvider.notifier).clearLog(logKey),
      fix: isLastBuildFailure
          ? OutputFix(
              AiAction.fixBuild.label,
              () => ref.read(aiRequestsProvider).fixBuild(),
            )
          : errorEntries.isEmpty
          ? null
          : OutputFix(
              AppStrings.fixErrors,
              () => ref
                  .read(aiRequestsProvider)
                  .fixErrors(errorEntries, errorSource),
            ),
    );
  }
}
