import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_metrics.dart';
import 'package:fide/providers/project_persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Info panel's metrics of the current project, starting again from
/// the cached ones when another project opens.
final projectMetricsProvider =
    NotifierProvider<ProjectMetricsNotifier, ProjectMetrics>(
      ProjectMetricsNotifier.new,
    );

/// The Info panel's metrics for one project, cached per project in
/// preferences: shown at once, whether or not preferences are loaded yet,
/// and saved once they are; cached metrics never replace newer ones.
class ProjectMetricsNotifier extends ProjectPersistedNotifier<ProjectMetrics> {
  /// Starts empty, then from the metrics cached for the current project.
  ProjectMetricsNotifier()
    : super(ProjectMetrics.empty, PrefKeys.projectMetricsPrefix);

  @override
  ProjectMetrics fromJson(Object? json) =>
      ProjectMetrics.fromJson(json as Map<String, dynamic>);

  @override
  Object? toJson(ProjectMetrics value) => value.toJson();

  /// Shows [metrics], measured in the project at [projectPath], and caches
  /// them for it once preferences load; without preferences they are only
  /// shown. Metrics of a project no longer open are dropped.
  Future<void> updateMetrics(String projectPath, ProjectMetrics metrics) =>
      persistFor(projectPath, metrics);
}
