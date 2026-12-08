import 'dart:async';

import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/project_info_state.dart';
import 'package:fide/providers/project_actions.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_metrics_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/project_analyzer.dart';
import 'package:flutter_riverpod/legacy.dart';

/// The measure of the open project its header refreshes; a new controller
/// per project, which measures it at once, dropped with the header.
final projectInfoControllerProvider =
    StateNotifierProvider.autoDispose<ProjectInfoController, ProjectInfoState>((
      ref,
    ) {
      final controller = ProjectInfoController(
        ref.watch(currentProjectPathProvider),
        analyzer: ref.read(projectAnalyzerProvider),
        metrics: ref.read(projectMetricsProvider.notifier),
      );
      // Marking it busy must wait for the build creating it; a failure
      // leaves the cached metrics shown
      unawaited(Future.microtask(controller.analyze));
      return controller;
    });

/// Measures the open project, writing the metrics it measures; marks the
/// state busy until it ends, whether it succeeds or fails.
class ProjectInfoController extends StateNotifier<ProjectInfoState>
    with ProjectActions<ProjectInfoState> {
  final ProjectAnalyzer _analyzer;

  final ProjectMetricsNotifier _metrics;

  @override
  final String? projectPath;

  /// Creates a controller for the project at [projectPath], measuring it
  /// with [analyzer] and showing what it measures through [metrics].
  ProjectInfoController(
    String? projectPath, {
    required ProjectAnalyzer analyzer,
    required ProjectMetricsNotifier metrics,
  }) : this._(projectPath, analyzer, metrics);

  ProjectInfoController._(this.projectPath, this._analyzer, this._metrics)
    : super(ProjectInfoState.initial);

  /// Measures the project again and shows the result; null when it
  /// worked, as there is nothing to tell.
  Future<ActionOutcome?> analyze() {
    return runAction('Failed to analyze project', _analyzing, (
      projectPath,
    ) async {
      final metrics = await _analyzer.analyze(projectPath);
      await _metrics.updateMetrics(projectPath, metrics);
      return null;
    });
  }

  /// Marks the analysis running or done.
  static ProjectInfoState _analyzing(ProjectInfoState state, bool busy) =>
      state.copyWith(isAnalyzing: busy);
}
