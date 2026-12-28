import 'package:fide/models/overview_check.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/overview_progress.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Where the check behind every measure of the open project's overview
/// stands. Watching it starts them all, fCheck's first, as the overview
/// waits for each one.
final overviewProgressProvider = Provider<OverviewProgress>(
  (ref) => OverviewProgress([
    for (final kind in OverviewMeasureKind.values)
      _joined(kind, [
        for (final source in _sourcesOf(kind))
          ref.watch(
            source.select(
              (state) => OverviewCheck(
                kind,
                isRunning: state.isLoading,
                hasFailed: state.hasError,
                hasResult: state.value != null,
              ),
            ),
          ),
      ]),
  ]),
);

/// The analyses the measure of [kind] is made of.
List<ProviderListenable<AsyncValue<Object?>>> _sourcesOf(
  OverviewMeasureKind kind,
) => switch (kind) {
  OverviewMeasureKind.code ||
  OverviewMeasureKind.localization ||
  OverviewMeasureKind.architecture ||
  OverviewMeasureKind.platforms => [projectOverviewProvider],
  OverviewMeasureKind.dartAnalyzer => [dartAnalysisProvider],
  OverviewMeasureKind.setup => [healthIndicatorsProvider],
  OverviewMeasureKind.accessibility => [colorContrastProvider],
  OverviewMeasureKind.deadParameters => [deadParametersProvider],
  OverviewMeasureKind.packages => [packageUpdatesProvider],
  OverviewMeasureKind.packageHealth => [
    packageRisksProvider,
    deadPackagesProvider,
  ],
  OverviewMeasureKind.coverage => [coverageProvider],
  OverviewMeasureKind.spelling => [spellingProvider],
  OverviewMeasureKind.appIcons => [appIconReviewProvider],
};

/// The one check of [kind] made of [parts]: running or failed as soon as
/// one is, its result in once all of theirs are.
OverviewCheck _joined(OverviewMeasureKind kind, List<OverviewCheck> parts) =>
    OverviewCheck(
      kind,
      isRunning: parts.any((part) => part.isRunning),
      hasFailed: parts.any((part) => part.hasFailed),
      hasResult: parts.every((part) => part.hasResult),
    );
