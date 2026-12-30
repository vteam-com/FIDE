import 'package:fide/models/debug_readiness.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/project_platforms_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The compile errors `dart analyze` found last, through [follow]: none
/// until the quality's analysis runs, which the Play button never starts.
final _analyzeErrorsProvider = follow(
  dartAnalysisProvider,
  (analysis) => analysis.value?.errorCount ?? 0,
  none: 0,
);

/// Whether the title bar's Play button can debug the open project on the
/// Run & Debug tab's platform, and the problem it knows of; null without
/// a project.
final debugReadinessProvider = Provider<DebugReadiness?>((ref) {
  final projectPath = ref.watch(currentProjectPathProvider);
  if (projectPath == null) return null;
  final platform = ref.watch(selectedPlatformProvider);
  final host = ref.watch(hostPlatformProvider);
  return DebugReadiness.of(
    platform,
    isConfigured: ref.watch(projectPlatformsProvider).contains(platform),
    canBuild: platform.canBuildOn(host),
    cannotBuildReason: platform.cannotBuildOn(host),
    lastBuildFailed: ref.watch(lastBuildErrorsProvider).isNotEmpty,
    analyzeErrors: ref.watch(_analyzeErrorsProvider),
  );
});
