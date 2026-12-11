import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/stat_card.dart';
import 'package:material_ui/material_ui.dart';

/// The project's code coverage from its last full test run: the share of
/// lines the tests ran, of branches they entered, when it was measured,
/// and what keeps the figure from being complete or current: files changed
/// since, files no test run loaded, code left out by `coverage:ignore`
/// comments.
class CoverageCard extends StatelessWidget {
  /// Creates the card showing [coverage].
  const CoverageCard(this.coverage, {super.key, this.action});

  /// Button at the end of the card; none when null.
  final Widget? action;

  /// The coverage shown.
  final CoverageReport coverage;

  @override
  Widget build(BuildContext context) {
    final coverage = this.coverage;
    final stale = coverage.stale.length;
    final notMeasured = coverage.notMeasured.length;
    return StatCard(
      icon: Icons.track_changes,
      title: 'Code coverage',
      value: coverage.measuredAt == null
          ? StatCard.text('No report')
          : BadgeStatus.score(coverage.percent, large: true),
      details: [
        if (coverage.measuredAt case final measuredAt?) ...[
          '${coverage.linesHit.localized} of '
              '${coverage.linesFound.count(AppStrings.lineNoun)} ran',
          'Branches: ${coverage.branchPercent}%, '
              '${coverage.branchesHit.localized} of '
              '${coverage.branchesFound.localized} entered',
          'Measured ${measuredAt.timeAgo()} by Run All Tests',
          if (stale > 0)
            '${stale.count(AppStrings.fileNoun)} changed since: run them again',
          if (notMeasured > 0)
            '${notMeasured.count(AppStrings.fileNoun)} not loaded by any test run',
          if (coverage.ignoredPlaces > 0)
            '${coverage.ignoredPlaces.count(AppStrings.placeNoun)} left out by '
                'coverage:ignore comments',
        ] else
          'Run All Tests in the Test panel to measure it',
      ],
      action: action,
    );
  }
}
