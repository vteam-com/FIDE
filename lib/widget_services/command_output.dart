import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widgets/fix_action.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The console of a [commandRunnerProvider] log, in an [OutputPanel]
/// shown once it has text: every line in the order it came, opening on
/// the errors of a failed run; the last failed build's errors
/// ([lastBuildErrorsProvider]) offer the fix code runs for their cause on
/// the log's [platform] when code knows one ([BuildFailure.cause], such as
/// Update Signing), else Fix with AI, which has the AI panel's Fix Build
/// edit the project until it builds; other errors, a failed test's or an
/// exception the running app threw, offer Fix Errors, which sends them to
/// the AI panel to fix their cause.
class CommandOutput extends ConsumerWidget {
  /// Creates the view of log [logKey], titled [title], whose errors come
  /// from [errorSource], the builds and runs of [platform] when it is one
  /// platform's.
  const CommandOutput({
    super.key,
    required this.logKey,
    required this.errorSource,
    this.platform,
    this.title = defaultTitle,
  });

  /// The title of an output shown among other sections.
  static const String defaultTitle = RunStrings.output;

  /// The section's title.
  final String title;

  /// What the log's errors come from, for the AI: running the app, a test
  /// run.
  final String errorSource;

  /// Key of the log shown.
  final String logKey;

  /// The platform whose builds and runs the log shows, whose failed
  /// build's cause code may fix; null for a log of no platform's, such as
  /// a test run's.
  final FlutterPlatform? platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only this log: other logs and status changes don't rebuild it
    final log = ref.watch(
      commandRunnerProvider.select((runs) => runs.logOf(logKey)),
    );
    final lastBuildErrors = ref.watch(lastBuildErrorsProvider);
    if (log.isEmpty) return const SizedBox.shrink();
    // Fix Build sends the last failed build's errors: offered only when
    // they are the ones shown, not another platform's or a test run's
    final isLastBuildFailure =
        lastBuildErrors.isNotEmpty && lastBuildErrors == log.errors;
    return OutputPanel.log(
      title: title,
      isExpanded: true,
      log: log,
      failed: log.failed,
      onClear: () => ref.read(commandRunnerProvider.notifier).clearLog(logKey),
      fix: isLastBuildFailure
          ? _buildFix(ref)
          : log.hasErrorEntries
          ? FixAction(
              RunStrings.fixErrors,
              // The entries read once pressed, not at each new line
              () => ref
                  .read(aiRequestsProvider)
                  .fixErrors(
                    ref.read(commandRunnerProvider).logOf(logKey).errorEntries,
                    errorSource,
                  ),
              usesAi: true,
            )
          : null,
    );
  }

  /// The fix of the last failed build, shown in this log: the one code
  /// runs for its cause on [platform] when it knows one, never the AI,
  /// else the AI's Fix Build.
  FixAction _buildFix(WidgetRef ref) {
    final failure = ref.watch(lastBuildFailureProvider);
    if ((platform, failure.cause) case (final platform?, final cause?)
        when failure.isFixedByCodeOn(platform)) {
      return FixAction(
        cause.fixLabel,
        () => RunActions.fixBuild(ref, platform, cause),
        // Opening Xcode fixes nothing itself: the glyph of what it does
        icon: cause == BuildFailureCause.xcodeAccountMissing
            ? FileAction.openWithDefaultApp.icon
            : AppIcon.fix,
      );
    }
    return FixAction(
      AiAction.fixBuild.label,
      () => ref.read(aiRequestsProvider).fixBuild(),
      usesAi: true,
    );
  }
}
