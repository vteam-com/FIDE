import 'package:fide/models/project_verdict.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/services/project_verdict_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The project overview's verdict on the open project, from the analyses
/// done so far, each measure joining as its analysis ends; null until the
/// project's quality is known.
final projectVerdictProvider = Provider<ProjectVerdict?>((ref) {
  final overview = ref.watch(lastValueOf(projectOverviewProvider));
  final quality = ref.watch(projectQualityProvider);
  if (overview == null || quality == null) return null;
  return ProjectVerdictBuilder.of(
    overview: overview,
    quality: quality,
    coverage: ref.watch(lastValueOf(coverageProvider)),
    spelling: ref.watch(lastValueOf(spellingProvider)),
    contrast: ref.watch(lastValueOf(colorContrastProvider)),
    appIcons: ref.watch(lastValueOf(appIconReviewProvider)),
    packages: ref.watch(packageListsProvider),
  );
});
