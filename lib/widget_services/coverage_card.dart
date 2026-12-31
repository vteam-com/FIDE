import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/stat_card.dart';
import 'package:material_ui/material_ui.dart';

/// The project's code coverage from its last full test run: the share of
/// lines the tests ran, of branches they entered, when it was measured,
/// and what keeps the figure from being complete or current: files changed
/// since, files no test run loaded, code left out by `coverage:ignore`
/// comments; and how far a good coverage is.
class CoverageCard extends StatelessWidget {
  /// Creates the card showing [coverage].
  const CoverageCard(this.coverage, {super.key, this.onMeasureChanged});

  /// The coverage shown.
  final CoverageReport coverage;

  /// Runs the tests reaching the files changed since, measuring them
  /// again, offered while there are some; disabled when null.
  final VoidCallback? onMeasureChanged;

  @override
  Widget build(BuildContext context) {
    final coverage = this.coverage;
    final stale = coverage.stale.length;
    final notMeasured = coverage.notMeasured.length;
    return StatCard(
      icon: TestView.coverage.icon,
      title: AppStrings.codeCoverage,
      value: coverage.measuredAt == null
          ? StatCard.text(TestStrings.noReport)
          : BadgeStatus.score(coverage.percent, large: true),
      rightWidget: coverage.hasReport && stale > 0
          ? CompactTextButton(
              icon: AppIcon.runAffected,
              label: TestStrings.runAffectedTests,
              onPressed: onMeasureChanged,
            )
          : null,
      details: [
        if (coverage.measuredAt case final measuredAt?) ...[
          TestStrings.linesHitOfLinesRan(
            coverage.linesHit.localized,
            coverage.linesFound.count(AppStrings.lineNoun),
          ),
          if (coverage.linesToGood case final lines when lines > 0)
            TestStrings.linesToGoodCoverage(
              lines.count(AppStrings.lineNoun),
              AppMetric.goodCoverage.percent,
            ),
          TestStrings.branchesEntered(
            coverage.branchPercent,
            coverage.branchesHit.localized,
            coverage.branchesFound.localized,
          ),
          [
            TestStrings.measuredByRunAllTests(measuredAt.timeAgo()),
            if (coverage.measuredAgain > 0)
              TestStrings.filesMeasuredAgain(
                coverage.measuredAgain.count(AppStrings.fileNoun),
              ),
          ].join(AppStrings.factSeparator),
          if (stale > 0)
            AppStrings.filesChangedSinceRunThemAgain(
              stale.count(AppStrings.fileNoun),
            ),
          if (notMeasured > 0)
            AppStrings.filesNotLoadedByAnyTest(
              notMeasured.count(AppStrings.fileNoun),
            ),
          if (coverage.ignoredPlaces > 0)
            TestStrings.placesLeftOutByCoverageIgnore(
              coverage.ignoredPlaces.count(AppStrings.placeNoun),
            ),
        ] else
          AppStrings.runAllTestsToMeasure,
      ],
    );
  }
}
