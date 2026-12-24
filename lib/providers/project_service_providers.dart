/// The providers of the services analyzing a project, and creating one.
library;

import 'dart:io';

import 'package:fide/providers/ai_service_providers.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/git_service_providers.dart';
import 'package:fide/providers/l10n_service_providers.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/services/code_review.dart';
import 'package:fide/services/color_contrast_analyzer.dart';
import 'package:fide/services/dead_package_analyzer.dart';
import 'package:fide/services/dead_parameter_analyzer.dart';
import 'package:fide/services/health_checker.dart';
import 'package:fide/services/package_changelog_service.dart';
import 'package:fide/services/package_health_service.dart';
import 'package:fide/services/package_resolution_reader.dart';
import 'package:fide/services/package_usage_analyzer.dart';
import 'package:fide/services/project_analyzer.dart';
import 'package:fide/services/project_creation_service.dart';
import 'package:fide/services/project_overview_service.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:fide/services/pubspec_sorter.dart';
import 'package:fide/services/spelling_analyzer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [PackageChangelogService] reading what a package's
/// releases changed, from the pub cache or pub.dev.
final packageChangelogServiceProvider = Provider<PackageChangelogService>(
  (ref) => PackageChangelogService(ref.watch(httpClientProvider)),
);

/// Provides the [PackageHealthService] reading how sound a project's
/// packages are, from the pub cache and pub.dev.
final packageHealthServiceProvider = Provider<PackageHealthService>(
  (ref) => PackageHealthService(ref.watch(httpClientProvider)),
);

/// Provides the [PackageResolutionReader] telling who holds a project's
/// packages back and what moves with each upgrade or override, offline,
/// from the user's pub cache.
final packageResolutionReaderProvider = Provider<PackageResolutionReader>(
  (_) => PackageResolutionReader(
    pubCache: PubDev.defaultPubCache(Platform.environment),
  ),
);

/// Provides the [CodeReview] that runs fcheck for the AI reviews, the
/// overview and the quick fixes.
final codeReviewProvider = Provider<CodeReview>((_) => const CodeReview());

/// Provides the [ColorContrastAnalyzer] behind the color contrast issue of
/// the project's quality.
final colorContrastAnalyzerProvider = Provider<ColorContrastAnalyzer>(
  (_) => const ColorContrastAnalyzer(),
);

/// Provides the [SpellingAnalyzer] behind the Spelling card: FIDE's own
/// check, a testing ground before fCheck may take it.
final spellingAnalyzerProvider = Provider<SpellingAnalyzer>(
  (_) => const SpellingAnalyzer(),
);

/// Provides the [DeadPackageAnalyzer] behind the Dead packages issue:
/// FIDE's own check, a testing ground before fCheck may take it.
final deadPackageAnalyzerProvider = Provider<DeadPackageAnalyzer>(
  (_) => const DeadPackageAnalyzer(),
);

/// Provides the [DeadParameterAnalyzer] behind the Dead parameters issue:
/// override in tests to fake the analysis.
final deadParameterAnalyzerProvider = Provider<DeadParameterAnalyzer>(
  (_) => const DeadParameterAnalyzer(),
);

/// Provides the [PackageUsageAnalyzer] telling how much of a package the
/// project uses: FIDE's own check, a testing ground before fCheck may
/// take it.
final packageUsageAnalyzerProvider = Provider<PackageUsageAnalyzer>(
  (_) => const PackageUsageAnalyzer(),
);

/// Provides the [HealthChecker] behind the health issues of the project's
/// quality.
final healthCheckerProvider = Provider<HealthChecker>(
  (ref) => HealthChecker(
    ref.watch(projectFileWalkerProvider),
    ref.watch(gitRunnerProvider),
    config: ref.watch(projectConfigReaderProvider),
  ),
);

/// Provides the [ProjectAnalyzer] that computes Info panel metrics.
final projectAnalyzerProvider = Provider<ProjectAnalyzer>(
  (ref) => ProjectAnalyzer(
    ref.watch(projectConfigReaderProvider),
    ref.watch(projectFileWalkerProvider),
  ),
);

/// Provides the [ProjectCreationService] the new-project wizard runs.
final projectCreationServiceProvider = Provider<ProjectCreationService>(
  (ref) => ProjectCreationService(
    ref.watch(processRunnerProvider),
    ref.watch(gitWorkTreeProvider),
    ref.watch(localizationSetupProvider),
    ref.watch(l10nGeneratorProvider),
    ref.watch(projectTemplateProvider),
    config: ref.watch(projectConfigReaderProvider),
    arb: ref.watch(arbServiceProvider),
  ),
);

/// Provides the [ProjectOverviewService] behind the center panel's project
/// overview.
final projectOverviewServiceProvider = Provider<ProjectOverviewService>(
  (ref) => ProjectOverviewService(
    ref.watch(codeReviewProvider),
    ref.watch(arbServiceProvider),
    ref.watch(projectConfigReaderProvider),
    ref.watch(cocoaPodsMigratorProvider),
  ),
);

/// Provides the [PubspecSorter] behind the Sort Dependencies quick fix.
final pubspecSorterProvider = Provider<PubspecSorter>(
  (ref) => PubspecSorter(
    files: ref.watch(fileContentReaderProvider),
    walker: ref.watch(projectFileWalkerProvider),
  ),
);
