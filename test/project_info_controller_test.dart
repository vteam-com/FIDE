import 'package:fide/models/project_info_state.dart';
import 'package:fide/models/project_metrics.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/project_info_controller.dart';
import 'package:fide/services/project_analyzer.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'disk_services.dart';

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
  late ProjectMetricsNotifier metrics;
  late ProjectInfoController controller;

  /// A controller for [projectPath], sharing the fakes' static state.
  ProjectInfoController build(String? projectPath) => ProjectInfoController(
    projectPath,
    analyzer: const FakeAnalyzer(),
    metrics: metrics,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FakeAnalyzer.metrics = const ProjectMetrics(name: 'demo');
    FakeAnalyzer.failure = null;
    FakeAnalyzer.analyses = 0;
    metrics = ProjectMetricsNotifier(SharedPreferences.getInstance(), null);
    controller = build(_project);
  });

  tearDown(() {
    controller.dispose();
    metrics.dispose();
  });

  test('analyzing shows the metrics measured and says nothing', () async {
    final states = <ProjectInfoState>[];
    controller.addListener(states.add, fireImmediately: false);

    final outcome = await controller.analyze();

    expect(outcome, isNull);
    expect(metrics.state.name, 'demo');
    expect(states.map((state) => state.isAnalyzing), [true, false]);
  });

  test('a failed analysis is reported and ends the busy state', () async {
    FakeAnalyzer.failure = StateError('no pubspec');

    final outcome = await controller.analyze();

    expect(outcome?.tone, StatusTone.error);
    expect(outcome?.message, startsWith('Failed to analyze project'));
    expect(controller.state.isAnalyzing, isFalse);
  });

  test('without a project, actions do nothing', () async {
    final idle = build(null);
    addTearDown(idle.dispose);

    expect(await idle.analyze(), isNull);
    expect(FakeAnalyzer.analyses, 0);
  });
}
