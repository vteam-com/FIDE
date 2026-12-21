import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/issue_details_dialog.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/widgets/center_view_button.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:material_ui/material_ui.dart';

/// A [QualityIssue] as one [TreeRow], the same in every panel: its tone's
/// icon, its heading in its tone's color, what it found dimmed after it,
/// the center view picturing it, if any (the architecture graph for
/// layers), and a How to Fix chevron opening the best practice, the findings, the
/// issue's quick fixes and its AI action, such as Localize with AI.
class IssueRow extends StatelessWidget {
  /// Creates the row for [issue].
  const IssueRow(this.issue, {super.key});

  /// The issue shown.
  final QualityIssue issue;
  @override
  Widget build(BuildContext context) {
    final onDetails = issue.hasDetails
        ? () => showDetails(context, issue)
        : null;
    return TreeRow(
      icon: StatusIndicator.tone(issue.tone),
      name: issue.heading,
      detail: issue.detail,
      nameStyle: issue.tone.toned(context, AppTextStyle.body),
      // The label is the whole message, read in full however narrow
      wraps: true,
      onTap: onDetails,
      actions: [
        if (CenterView.picturing(issue) case final view?)
          CenterViewButton(view),
        if (onDetails != null)
          CompactIconButton(
            icon: AppIcon.review,
            tooltip: AppStrings.howToFix,
            onPressed: onDetails,
          ),
      ],
    );
  }

  /// One row per issue of [issues], in their order.
  static List<IssueRow> all(List<QualityIssue> issues) => [
    for (final issue in issues) IssueRow(issue),
  ];

  /// Shows the best practice fixing [issue], its findings and its fixes,
  /// which run in the same dialog, titled by its label in its tone's
  /// color: its How to Fix, wherever offered.
  static Future<void> showDetails(BuildContext context, QualityIssue issue) =>
      showDialog<void>(
        context: context,
        builder: (_) => IssueDetailsDialog(
          issue: issue,
          title: Text(issue.label, style: issue.tone.toned(context)),
        ),
      );
}
