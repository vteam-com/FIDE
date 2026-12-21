import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/ollama_step.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/tool_status_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Where the local Ollama setup stands and the one button completing it
/// (install, start or download the model), a [ToolStatusRow] alike in the
/// AI panel and the new-project wizard, as Flutter's and Git's are there;
/// "Setting up Ollama…" while that runs.
class OllamaSetupAction extends ConsumerWidget {
  /// Creates the setup's state and action.
  const OllamaSetupAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(ollamaStatusProvider).value;
    if (step == null) return const LoadingPlaceholder();
    final actionLabel = step.actionLabel;
    final isFixing = ref.watch(ollamaSetupRunningProvider);
    return ToolStatusRow(
      tone: switch (step) {
        _ when isFixing => StatusTone.info,
        OllamaStep.ready => StatusTone.success,
        _ => StatusTone.warning,
      },
      label: isFixing ? AiStrings.settingUpOllama : step.message,
      action: actionLabel == null || isFixing
          ? null
          : PrimaryButton(
              onPressed: () => _fix(context, ref, step),
              label: actionLabel,
            ),
    );
  }

  /// Runs the action completing [step], telling over [context] what it
  /// did or why it failed.
  static Future<void> _fix(
    BuildContext context,
    WidgetRef ref,
    OllamaStep step,
  ) => report(
    context,
    ref.read(ollamaStatusProvider.notifier).fix,
    step.failedAction!,
  );

  /// Runs [setup], a step of the Ollama setup such as downloading a model,
  /// telling over [context] what it did, when it says, or why it failed,
  /// saying it failed to [failedAction].
  static Future<void> report(
    BuildContext context,
    Future<String?> Function() setup,
    String failedAction,
  ) async {
    try {
      final done = await setup();
      if (context.mounted && done != null) MessageBox.showInfo(context, done);
    } catch (e) {
      if (context.mounted) {
        MessageBox.showError(context, ReadableError.failed(failedAction, e));
      }
    }
  }
}
