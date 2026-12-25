import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/stat_card.dart';
import 'package:material_ui/material_ui.dart';

/// The open project's [quality] in the Test tab's Quality view: its score
/// over the issues behind it, each the same `IssueRow` as in the
/// overview's Worth a look, copied by the same Copy Findings, or what a
/// clean score means.
class ProjectQualityCard extends StatelessWidget {
  /// Creates the card showing [quality].
  const ProjectQualityCard(this.quality, {super.key});

  /// The score and issues shown.
  final ProjectQuality quality;

  @override
  Widget build(BuildContext context) {
    final issues = quality.issues;
    return StatCard(
      icon: TestView.quality.icon,
      title: AppStrings.quality,
      value: BadgeStatus.score(quality.score, large: true),
      rows: IssueRow.all(issues),
      details: [if (issues.isEmpty) QualityStrings.qualityAllClear],
      rightWidget: issues.isEmpty
          ? null
          : CopyButton.findings(text: () => quality.shareText),
    );
  }
}
