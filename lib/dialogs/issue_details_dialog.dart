import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/dialogs/quick_fix_prompts.dart';
import 'package:fide/dialogs/string_review_dialog.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_baseline.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/string_review.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/quality_baseline_reader.dart';
import 'package:fide/providers/quick_fix_controller.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:fide/widgets/ai_button.dart';
import 'package:fide/widgets/app_dialog.dart';
import 'package:fide/widgets/blocking_task_progress.dart';
import 'package:fide/widgets/fix_action.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:fide/widgets/markdown_text.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/quick_fix_icon.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/task_outcome_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A [QualityIssue]'s details, one dialog from the problem to its fix:
/// the best practice and the findings with the issue's quick fixes and AI
/// action, and each finding's own fix, when code can fix it alone; a fix
/// pressed there runs in the dialog itself, blocking the app as
/// [BlockingTaskDialog] does, each finding ticked off as its file is
/// fixed, then the outcome in place of the progress, with Close.
class IssueDetailsDialog extends ConsumerStatefulWidget {
  /// Creates the details of [issue], titled [title].
  const IssueDetailsDialog({
    super.key,
    required this.issue,
    required this.title,
  });

  /// The issue shown.
  final QualityIssue issue;

  /// The issue's label, in its tone's color.
  final Widget title;

  @override
  ConsumerState<IssueDetailsDialog> createState() => _IssueDetailsDialogState();
}

class _IssueDetailsDialogState extends ConsumerState<IssueDetailsDialog> {
  /// The fix running or run in the dialog; null before one is pressed.
  BlockingTask? _task;

  /// Whether [_task] still runs.
  bool _running = false;

  /// How the fix ended, once it did.
  ActionOutcome? _outcome;

  /// The quality before the fix ran, which its outcome compares the score
  /// after it with.
  QualityBaseline? _baseline;

  /// The finding whose own fix runs or ran, the only one listed then;
  /// null for a fix of the whole issue.
  QualityFinding? _fixing;

  @override
  void dispose() {
    _task?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final issue = widget.issue;
    final guidance = issue.guidance;
    final task = _task;
    return PopScope(
      canPop: !_running,
      child: AppDialog(
        title: widget.title,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.large,
          children: [
            if (task != null)
              _status(task)
            else if (guidance != null) ...[
              const SectionTitle(AppStrings.bestPractice),
              MarkdownText(
                data: guidance,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ],
            if (issue.findings.isNotEmpty) ..._findings(task),
          ],
        ),
        actions: _actions(task),
      ),
    );
  }

  /// The fix's progress while it runs, then how it ended.
  Widget _status(BlockingTask task) {
    final outcome = _outcome;
    final baseline = _baseline;
    if (outcome == null || baseline == null) {
      return BlockingTaskProgress(task);
    }
    return TaskOutcomeView(outcome, baseline: baseline);
  }

  /// The findings, ticked off by [task] once a fix runs; the one its own
  /// fix runs on alone.
  List<Widget> _findings(BlockingTask? task) {
    final fixing = _fixing;
    final findings = fixing == null ? widget.issue.findings : [fixing];
    if (task == null) {
      return [
        SectionTitle(AppStrings.findings, count: findings.length),
        Text(
          'Tap a finding to open it in the editor.',
          style: AppTextStyle.secondary(context),
        ),
        Column(children: [for (final f in findings) _findingRow(f, null)]),
      ];
    }
    return [
      ListenableBuilder(
        listenable: Listenable.merge([task.working, task.finished]),
        builder: (_, _) {
          final fixed = findings
              .where((f) => task.finished.value[f.location.path] ?? false)
              .length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.large,
            children: [
              SectionTitle(AppStrings.findings, count: findings.length),
              Text(
                '${fixed.localized} of ${findings.length.localized} fixed',
                style: AppTextStyle.secondary(context),
              ),
              Column(
                children: [for (final f in findings) _findingRow(f, task)],
              ),
            ],
          );
        },
      ),
    ];
  }

  /// One finding, marked by [task] as fixed, left or being fixed once a
  /// fix runs, else offering its own fix; opens its file at its line when
  /// tapped, but while it runs.
  Widget _findingRow(QualityFinding finding, BlockingTask? task) {
    final fix = finding.fix;
    final issue = widget.issue;
    final state = task?.finished.value[finding.location.path];
    final icon = switch (state) {
      true => StatusIndicator.tone(StatusTone.success),
      false => StatusIndicator.tone(StatusTone.error),
      null when task?.working.value == finding.location.path => StatusIndicator(
        icon: Icons.arrow_forward,
        color: StatusTone.info.color,
      ),
      null => StatusIndicator.tone(issue.tone),
    };
    return LocationRow(
      icon: icon,
      name: finding.text,
      path: finding.location.path,
      line: finding.location.line,
      rootPath: issue.rootPath,
      actions: [
        if (fix != null && task == null)
          FixAction(
            fix.label,
            () => _fixFinding(finding),
          ).compactButton(isRunning: false),
      ],
      onTap: _running
          ? null
          : () {
              Navigator.of(context).pop();
              openFileAtLine(
                ref.read,
                finding.location.path,
                finding.location.line,
              );
            },
    );
  }

  /// Cancel while a fix runs, Close once it ended, else Close, Copy List
  /// (the issue as text to share with a developer or an AI agent), the
  /// quick fixes and the AI action.
  List<Widget> _actions(BlockingTask? task) {
    if (task != null && _running) {
      return [
        SecondaryButton(
          label: AppStrings.cancel,
          // A finding's own fix writes its files at once
          onPressed: task.isCancelled || _fixing != null
              ? null
              : () => _cancel(task),
        ),
      ];
    }
    final close = SecondaryButton(
      label: AppStrings.close,
      onPressed: () => Navigator.of(context).pop(),
    );
    if (task != null) return [close];
    final issue = widget.issue;
    final fixRequest = issue.fixRequest;
    final quickFixes = issue.quickFixes;
    return [
      close,
      if (issue.findings.isNotEmpty)
        SecondaryButton(
          icon: AppIcon.copy,
          label: AppStrings.copyList,
          onPressed: () => MessageBox.copyToClipboard(context, issue.shareText),
        ),
      // The string fixes are picked per string, grouped by role
      if (StringFix.anyIn(quickFixes))
        PrimaryButton(
          icon: Icons.checklist,
          label: QuickFixController.reviewStringsLabel,
          onPressed: _reviewStrings,
        ),
      for (final quickFix in quickFixes)
        if (StringFix.of(quickFix) == null)
          PrimaryButton(
            icon: quickFix.icon,
            label: quickFix.label,
            onPressed: () => _fix(quickFix),
          ),
      if (fixRequest != null)
        AiButton(
          label: issue.aiActionLabel!,
          onPressed: () => _askAi(fixRequest),
          besideQuickFix: quickFixes.isNotEmpty,
        ),
    ];
  }

  /// Runs [fix] in the dialog, pressing it having confirmed it; a fix
  /// asking the model runs as a task in the AI panel instead.
  Future<void> _fix(QuickFix fix) async {
    if (fix.usesAi) {
      final outer = Navigator.of(context).context;
      Navigator.of(context).pop();
      applyQuickFix(outer, ref, fix);
      return;
    }
    final task = BlockingTask(QuickFixRunner.analyzingStep, confirmed: true);
    setState(() {
      _task = task;
      _running = true;
      _baseline = readQualityBaseline(ref.read);
    });
    await ref
        .read(quickFixControllerProvider)
        .apply(
          fix,
          confirm: (_, _) async => true,
          notify: (message, tone) =>
              _outcome = ActionOutcome.toned(message, tone),
          block: (_, run) => run(task),
        );
    if (!mounted) return;
    setState(() {
      _running = false;
      _outcome ??= ActionOutcome.info('${fix.label}: nothing to do');
    });
  }

  /// Runs [finding]'s own fix in the dialog, pressing it having confirmed
  /// it, listing that finding alone.
  Future<void> _fixFinding(QualityFinding finding) async {
    final fix = finding.fix!;
    final path = finding.location.path;
    final task = BlockingTask(AppStrings.applyingTheFix, confirmed: true)
      ..startFile(path);
    setState(() {
      _task = task;
      _running = true;
      _fixing = finding;
      _baseline = readQualityBaseline(ref.read);
    });
    final outcome = await ref.read(quickFixControllerProvider).fixFinding(fix);
    task.finishFiles([path], succeeded: outcome?.tone == StatusTone.success);
    if (!mounted) return;
    setState(() {
      _running = false;
      _outcome = outcome ?? ActionOutcome.info('${fix.label}: nothing to do');
    });
  }

  /// Asks the running fix to stop after its current file.
  void _cancel(BlockingTask task) {
    task
      ..cancel()
      ..report(BlockingTaskDialog.cancellingStep);
    setState(() {});
  }

  /// Closes the dialog and has the user pick strings of the open project
  /// to fix in a [StringReviewDialog], then applies the fix they picked.
  void _reviewStrings() {
    final outer = Navigator.of(context).context;
    final reporter = QuickFixReporter(outer);
    Navigator.of(context).pop();
    ref
        .read(quickFixControllerProvider)
        .reviewStrings(
          choose: (review) async => outer.mounted
              ? StringReviewDialog.show(
                  outer,
                  review,
                  onOpen: (string) =>
                      openFileAtLine(ref.read, string.path, string.line),
                )
              : null,
          confirm: confirmQuickFixOver(outer),
          notify: reporter.notify,
          block: reporter.block,
        );
  }

  /// Closes the dialog and sends [request] to the AI panel.
  void _askAi(String request) {
    Navigator.of(context).pop();
    ref.read(aiRequestsProvider).ask(request);
  }
}
