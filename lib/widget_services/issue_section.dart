import 'package:fide/constants/constants.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// An expanded [SectionPanel] titled [title] listing [issues] as
/// [IssueRow]s, or [emptyLabel] as a success when there are none.
class IssueSection extends StatelessWidget {
  /// Creates the section listing [issues].
  const IssueSection({
    super.key,
    required this.title,
    required this.issues,
    required this.emptyLabel,
    this.rightWidget,
    this.icon,
    this.count,
  });

  /// Shown as a counter at the end of the header; none when null.
  final int? count;

  /// Shown as a success when [issues] is empty.
  final String emptyLabel;

  /// Glyph before the title; none when null.
  final IconData? icon;

  /// The issues listed.
  final List<QualityIssue> issues;

  /// Shown at the end of the header, such as a score.
  final Widget? rightWidget;

  /// The section heading.
  final String title;
  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      title: title,
      icon: icon,
      count: count,
      isExpanded: true,
      rightWidget: rightWidget,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.tiny,
        children: [
          if (issues.isEmpty)
            StatusIndicator.tone(StatusTone.success, label: emptyLabel),
          ...IssueRow.all(issues),
        ],
      ),
    );
  }
}
