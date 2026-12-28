import 'package:fide/models/dead_package_issues.dart';
import 'package:fide/models/dead_parameter_issues.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/services/project_verdict_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The project overview's verdict on the open project, from the analyses
/// done so far, each measure joining as its analysis ends.
final projectVerdictProvider = Provider<ProjectVerdict>((ref) {
  final root = ref.watch(currentProjectPathProvider) ?? '';
  final dart = ref.watch(lastValueOf(dartAnalysisProvider));
  final health = ref.watch(lastValueOf(healthIndicatorsProvider));
  final deadParameters = ref.watch(lastValueOf(deadParametersProvider));
  final risks = ref.watch(lastValueOf(packageRisksProvider));
  final deadPackages = ref.watch(lastValueOf(deadPackagesProvider));
  return ProjectVerdictBuilder.of(
    overview: ref.watch(lastValueOf(projectOverviewProvider)),
    quality: ref.watch(projectQualityProvider),
    found: {
      if (dart != null) OverviewMeasureKind.dartAnalyzer: dart.issues,
      if (health != null) OverviewMeasureKind.setup: health.issues(root),
      if (deadParameters != null)
        OverviewMeasureKind.deadParameters: [?deadParameters.issue(root)],
      if (risks != null && deadPackages != null)
        OverviewMeasureKind.packageHealth: [
          ...risks.issues(root),
          ?deadPackages.issue(root),
        ],
    },
    coverage: ref.watch(lastValueOf(coverageProvider)),
    spelling: ref.watch(lastValueOf(spellingProvider)),
    contrast: ref.watch(lastValueOf(colorContrastProvider)),
    appIcons: ref.watch(lastValueOf(appIconReviewProvider)),
    packages: ref.watch(packageListsProvider),
  );
});
