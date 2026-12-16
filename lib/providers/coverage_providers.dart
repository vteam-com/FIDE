import 'dart:isolate';

import 'package:fide/models/coverage_hints.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/providers/project_analysis_provider.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/coverage_analyzer.dart';
import 'package:fide/services/coverage_ignorer.dart';
import 'package:fide/services/widget_test_generator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [CoverageAnalyzer] reading the coverage report behind
/// [coverageProvider].
final coverageAnalyzerProvider = Provider<CoverageAnalyzer>(
  (_) => const CoverageAnalyzer(),
);

/// Provides the [CoverageIgnorer] behind Ignore in Coverage, reading the
/// files as the editor does.
final coverageIgnorerProvider = Provider<CoverageIgnorer>(
  (ref) => CoverageIgnorer(reader: ref.read(fileContentReaderProvider)),
);

/// Provides the [WidgetTestGenerator] behind Write Widget Tests.
final widgetTestGeneratorProvider = Provider<WidgetTestGenerator>(
  (_) => const WidgetTestGenerator(),
);

/// What the open project's fCheck analysis tells of its code that sorts
/// its coverage gaps, none until it is analyzed; notifying only when they
/// tell something new, as most analyses after a save find the same dead
/// code and tested files.
final coverageHintsProvider = Provider<CoverageHints>((ref) {
  final code = ref.watch(overviewCodeProvider);
  return code == null ? const CoverageHints() : CoverageHints.of(code);
});

/// The current project's coverage from its last full test run, or null
/// without a project, its gaps sorted with what fCheck's analysis tells
/// once there is one; read again once saves pause, as a save makes its
/// file's coverage stale, after each full test run, which invalidates it,
/// and when the analysis tells new hints, never only because the overview
/// is analyzed again; one read at a time, off the UI thread.
final coverageProvider = projectAnalysisProvider<CoverageReport>((
  ref,
  projectPath,
) {
  final hints = ref.watch(coverageHintsProvider);
  final analyzer = ref.watch(coverageAnalyzerProvider);
  return () => Isolate.run(() => analyzer.analyze(projectPath, hints: hints));
});
