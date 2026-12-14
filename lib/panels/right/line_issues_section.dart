import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/widget_services/issue_fixes.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widgets/ai_button.dart';
import 'package:fide/widgets/fix_action.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/row_text_indent.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Info tab's section listing the quality [issues] found on the
/// editor caret's line: each issue's row, with its How to Fix, then each
/// of its findings there with its own fix, then the issue's fixes when
/// no finding has one of its own ([IssueFix.of]).
class LineIssuesSection extends ConsumerWidget {
  /// Creates the section listing [issues].
  const LineIssuesSection({super.key, required this.issues});

  /// The issues of the caret's line, each holding only its findings there.
  final List<QualityIssue> issues;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionPanel(
      title: AppStrings.onThisLine,
      count: issues.fold<int>(0, (sum, issue) => sum + issue.findings.length),
      isExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final issue in issues) ..._issue(context, ref, issue)],
      ),
    );
  }

  /// [issue]'s row, its findings' rows and its own fixes' buttons.
  List<Widget> _issue(BuildContext context, WidgetRef ref, QualityIssue issue) {
    final fixes = IssueFix.of(issue);
    final whole = [
      for (final fix in fixes)
        if (fix.finding == null) fix,
    ];
    final hasCodeFix = fixes.any((fix) => !fix.usesAi);
    return [
      IssueRow(issue),
      for (final finding in issue.findings)
        _finding(context, ref, issue, finding, fixes),
      if (whole.isNotEmpty)
        RowTextIndent(
          child: Wrap(
            spacing: AppSpacing.medium,
            runSpacing: AppSpacing.medium,
            children: [
              for (final fix in whole)
                fix.usesAi
                    ? AiButton(
                        label: fix.label,
                        onPressed: () => fix.run(context, ref),
                        besideQuickFix: hasCodeFix,
                      )
                    : PrimaryButton(
                        icon: fix.icon,
                        label: fix.label,
                        onPressed: () => fix.run(context, ref),
                      ),
            ],
          ),
        ),
    ];
  }

  /// [finding]'s row under its [issue]'s, offering its own fix among
  /// [fixes], if it has one.
  Widget _finding(
    BuildContext context,
    WidgetRef ref,
    QualityIssue issue,
    QualityFinding finding,
    List<IssueFix> fixes,
  ) => TreeRow(
    depth: 1,
    icon: StatusIndicator.tone(issue.tone),
    name: finding.text,
    // The whole finding, should the row be too narrow for it
    note: finding.text,
    actions: [
      for (final fix in fixes)
        if (identical(fix.finding, finding))
          FixAction(
            fix.label,
            () => fix.run(context, ref),
          ).compactButton(isRunning: false),
    ],
  );
}
