import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The console of a [commandRunnerProvider] log, in an [OutputPanel]
/// shown once it has text: every line in the order it came, opening on
/// the errors of a failed run; the last failed build's errors
/// ([lastBuildErrorsProvider]) offer Fix with AI, which has the AI panel's
/// Fix Build edit the project until it builds.
class CommandOutput extends ConsumerWidget {
  /// Creates the view of log [logKey].
  const CommandOutput({super.key, required this.logKey});

  /// Key of the log shown.
  final String logKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only this log's text: other logs and status changes don't rebuild it
    final (:text, :errorLines, :errors, :failed) = ref.watch(
      commandRunnerProvider.select((runs) {
        final log = runs.logOf(logKey);
        return (
          text: log.text,
          errorLines: log.errorLines,
          errors: log.errors,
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
      title: 'Output',
      isExpanded: true,
      text: text,
      errorLines: errorLines,
      failed: failed,
      onClear: () => ref.read(commandRunnerProvider.notifier).clearLog(logKey),
      onFixBuild: isLastBuildFailure
          ? () => ref.read(aiRequestsProvider).fixBuild()
          : null,
    );
  }
}
