import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/providers/project_findings.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/build_checker.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/code_navigator.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/test_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Provides the [BuildChecker] the AI agent checks its work with.
final buildCheckerProvider = Provider<BuildChecker>(
  (ref) => BuildChecker(
    ref.watch(dartAnalyzerProvider),
    ref.watch(flutterBuildServiceProvider),
  ),
);

/// Provides the [AgentInsightsFactory] wiring the AI agents to what FIDE
/// knows of the open project.
final agentInsightsFactoryProvider = Provider<AgentInsightsFactory>(
  (ref) => AgentInsightsFactory(
    checker: ref.watch(buildCheckerProvider),
    navigator: () => ref.read(referenceFinderProvider),
    findings: ref.watch(projectFindingsProvider),
    git: ref.watch(gitDiffsProvider),
    tests: ref.watch(testRunnerProvider),
  ),
);

/// Makes the [AgentInsights] the AI agents read of a project beyond its
/// files, each through the very service the UI reads.
class AgentInsightsFactory {
  /// Creates a factory of insights finding uses through the project's
  /// [_navigator], reading what `dart analyze` finds with [_checker], what
  /// FIDE's analyses find with [_findings] and what changed with [_git],
  /// and running tests with [_tests].
  const AgentInsightsFactory({
    required this._checker,
    required this._navigator,
    required this._findings,
    required this._git,
    required this._tests,
  });

  final BuildChecker _checker;

  /// The open project's resolved analysis; null while none is open.
  final CodeNavigator? Function() _navigator;

  /// What FIDE's analyses find in the open project.
  final ProjectFindings _findings;

  final GitDiffs _git;

  final TestRunner _tests;

  /// What an agent working on the project at [projectPath], stopped by
  /// [cancel], reads.
  AgentInsights of(String projectPath, AiCancelToken cancel) => AgentInsights(
    findReferences: (path, line, column) => cancel.tellingWhy(() async {
      final navigator = _navigator();
      if (navigator == null) throw StateError(AppStrings.noProjectIsOpen);
      return navigator.find(
        filePath: p.join(projectPath, path),
        line: line,
        column: column,
      );
    }),
    diagnostics: (path) => cancel.tellingWhy(
      () => _checker.diagnosticsUnder(projectPath, path, cancel),
    ),
    findings: (kind) => cancel.tellingWhy(() => _findings.of(kind)),
    gitChanges: (path) => _git.changesUnder(
      projectPath,
      path,
      commits: AppMetric.aiGitCommitsListed,
    ),
    runTests: (path) => _tests.runCollected(projectPath, path),
  );
}
