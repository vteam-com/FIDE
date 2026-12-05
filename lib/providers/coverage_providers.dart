import 'dart:isolate';

import 'package:fide/models/coverage_hints.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/services/coverage_analyzer.dart';
import 'package:fide/services/serial_runs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

/// The reads of the coverage report behind [coverageProvider], one at a
/// time.
final _coverageRunsProvider = Provider<SerialRuns>((_) => SerialRuns());

/// The current project's coverage from its last full test run, or null
/// without a project, its gaps sorted with what fCheck's analysis tells
/// once there is one; read again once saves pause, as a save makes its
/// file's coverage stale, and after each full test run, which invalidates
/// it; one read at a time, off the UI thread.
final coverageProvider = FutureProvider<CoverageReport?>((ref) async {
  final projectPath = ref.watch(currentProjectPathProvider);
  if (projectPath == null) return null;
  final code = ref.watch(projectOverviewProvider).value?.code;
  final hints = code == null ? const CoverageHints() : CoverageHints.of(code);
  return afterSavesPause(
    ref,
    ref.read(_coverageRunsProvider),
    () => Isolate.run(
      () => const CoverageAnalyzer().analyze(projectPath, hints: hints),
    ),
  );
});

/// The view the Test tab shows.
final testViewProvider = StateProvider<TestView>((_) => TestView.tests);
