import 'dart:async';

import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/project_info_state.dart';
import 'package:fide/providers/project_actions.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_metrics_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The measure of the open project its header refreshes; built again per
/// project, which it measures at once, dropped with the header.
final projectInfoControllerProvider =
    NotifierProvider.autoDispose<ProjectInfoController, ProjectInfoState>(
      ProjectInfoController.new,
    );

/// Measures the open project, writing the metrics it measures; marks the
/// state busy until it ends, whether it succeeds or fails.
class ProjectInfoController extends Notifier<ProjectInfoState>
    with ProjectActions<ProjectInfoState> {
  /// The project measured; null without one.
  String? _projectPath;

  @override
  String? get projectPath => _projectPath;

  /// Starts measuring the open project, as soon as this build ends: marking
  /// it busy must wait for it; a failure leaves the cached metrics shown.
  @override
  ProjectInfoState build() {
    _projectPath = ref.watch(currentProjectPathProvider);
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    unawaited(
      Future.microtask(() async {
        if (built.mounted) await analyze();
      }),
    );
    return ProjectInfoState.initial;
  }

  /// Measures the project again and shows the result; null when it
  /// worked, as there is nothing to tell.
  Future<ActionOutcome?> analyze() {
    final analyzer = ref.read(projectAnalyzerProvider);
    final metrics = ref.read(projectMetricsProvider.notifier);
    return runAction('Failed to analyze project', _analyzing, (
      projectPath,
    ) async {
      await metrics.updateMetrics(
        projectPath,
        await analyzer.analyze(projectPath),
      );
      return null;
    });
  }

  /// Marks the analysis running or done.
  static ProjectInfoState _analyzing(ProjectInfoState state, bool busy) =>
      state.copyWith(isAnalyzing: busy);
}
