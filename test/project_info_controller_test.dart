import 'package:fide/models/project_info_state.dart';
import 'package:fide/models/project_metrics.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/project_info_controller.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/project_analyzer.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'disk_services.dart';
import 'notifier_container.dart';

/// The project every test opens.
const String _project = '/demo';

/// Measures nothing: answers [analyze] with [metrics], or throws
/// [failure].
class FakeAnalyzer extends ProjectAnalyzer {
  const FakeAnalyzer() : super(const ProjectConfigReader(), diskWalker);

  static ProjectMetrics metrics = const ProjectMetrics(name: 'demo');
  static Object? failure;
  static int analyses = 0;

  @override
  Future<ProjectMetrics> analyze(String projectPath) async {
    analyses++;
    if (failure case final error?) throw error;
    return metrics;
  }
}

void main() {
  late ProviderContainer container;
  late ProjectInfoController controller;

  /// A controller for [projectPath], sharing the fakes' static state, kept
  /// until the test ends; the measure it starts with done and not counted.
  Future<ProjectInfoController> build(String? projectPath) async {
    container = prefsContainer(
      overrides: [
        currentProjectPathProvider.overrideWithValue(projectPath),
        projectAnalyzerProvider.overrideWithValue(const FakeAnalyzer()),
      ],
    );
    container.listen(projectInfoControllerProvider, (_, _) {});
    await pumpEventQueue();
    FakeAnalyzer.analyses = 0;
    return container.read(projectInfoControllerProvider.notifier);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FakeAnalyzer.metrics = const ProjectMetrics(name: 'demo');
    FakeAnalyzer.failure = null;
    FakeAnalyzer.analyses = 0;
    controller = await build(_project);
  });

  test('builds measuring the project', () async {
    FakeAnalyzer.metrics = const ProjectMetrics(name: 'measured');

    container.invalidate(projectInfoControllerProvider);
    container.read(projectInfoControllerProvider);
    await pumpEventQueue();

    expect(FakeAnalyzer.analyses, 1);
    expect(container.read(projectMetricsProvider).name, 'measured');
  });

  test('analyzing shows the metrics measured and says nothing', () async {
    final states = <ProjectInfoState>[];
    container.listen(
      projectInfoControllerProvider,
      (_, next) => states.add(next),
    );

    final outcome = await controller.analyze();

    expect(outcome, isNull);
    expect(container.read(projectMetricsProvider).name, 'demo');
    expect(states.map((state) => state.isAnalyzing), [true, false]);
  });

  test('a failed analysis is reported and ends the busy state', () async {
    FakeAnalyzer.failure = StateError('no pubspec');

    final outcome = await controller.analyze();

    expect(outcome?.tone, StatusTone.error);
    expect(outcome?.message, startsWith('Failed to analyze the project'));
    expect(controller.state.isAnalyzing, isFalse);
  });

  test('without a project, actions do nothing', () async {
    final idle = await build(null);

    expect(await idle.analyze(), isNull);
    expect(FakeAnalyzer.analyses, 0);
  });
}
