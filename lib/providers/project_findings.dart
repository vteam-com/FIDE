import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/color_contrast_issues.dart';
import 'package:fide/models/coverage_issues.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/dead_package_issues.dart';
import 'package:fide/models/dead_parameter_issues.dart';
import 'package:fide/models/finding_kind.dart';
import 'package:fide/models/package_update_issues.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/spelling_issues.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:logging/logging.dart';

/// Provides the [ProjectFindings] the AI agent reads what is wrong with
/// the open project from.
final projectFindingsProvider = Provider<ProjectFindings>(ProjectFindings.new);

/// What FIDE's analyses find in the open project, by [FindingKind]: the
/// results the overview, the badges and the editor show, waited for while
/// they run, so the AI agent reads what code found instead of looking for
/// it file by file. Each kind waits only for the analyses finding it.
class ProjectFindings {
  /// Creates the reader of the analyses through [_ref].
  const ProjectFindings(this._ref);

  static final Logger _logger = Logger('ProjectFindings');

  final Ref _ref;

  /// The issues of [kind] in the open project's files as they are now: the
  /// analyses already made, or, when a file changed since, as the agent's
  /// own edits do while its task holds the analyses back, those [kind]
  /// needs run again.
  ///
  /// Throws a [StateError] saying why without a project, when an analysis
  /// failed, or for the coverage before it is measured; among
  /// [FindingKind.all], such an analysis is an issue saying so.
  Future<List<QualityIssue>> of(FindingKind kind) async {
    final projectPath = _ref.read(currentProjectPathProvider);
    if (projectPath == null) throw StateError(AppStrings.noProjectIsOpen);
    // Every analysis starts over at the same saves, so fCheck's being of
    // the files as they are now tells the others are too
    if (await _ref.read(savedCodeMetricsProvider)(projectPath) == null) {
      _sourcesOf(kind).toSet().forEach(_ref.invalidate);
    }
    if (kind != FindingKind.all) return _find(kind, projectPath);
    final found = await Future.wait([
      _toldWhenFailed(DartAnalysis.title, _diagnostics()),
      _toldWhenFailed(QualityStrings.healthChecks, _healthIssues(projectPath)),
      for (final kind in FindingKind.values)
        if (kind != FindingKind.all)
          _toldWhenFailed(kind.id, _find(kind, projectPath)),
    ]);
    return [for (final issues in found) ...issues];
  }

  /// The analyses [of] reads for [kind].
  static List<ProviderOrFamily> _sourcesOf(FindingKind kind) => switch (kind) {
    FindingKind.all => [
      dartAnalysisProvider,
      healthIndicatorsProvider,
      for (final kind in FindingKind.values)
        if (kind != FindingKind.all) ..._sourcesOf(kind),
    ],
    FindingKind.spelling => [spellingProvider],
    FindingKind.contrast => [colorContrastProvider],
    FindingKind.packages => [packageUpdatesProvider, deadPackagesProvider],
    FindingKind.coverage => [coverageProvider],
    FindingKind.deadCode => [projectOverviewProvider, deadParametersProvider],
    FindingKind.duplicateCode ||
    FindingKind.strings ||
    FindingKind.layers ||
    FindingKind.secrets ||
    FindingKind.codeStyle => [projectOverviewProvider],
  };

  /// The issues of [kind], one of the kinds but [FindingKind.all], in the
  /// project at [projectPath].
  ///
  /// Throws a [StateError] saying why it can't tell.
  Future<List<QualityIssue>> _find(
    FindingKind kind,
    String projectPath,
  ) async => switch (kind) {
    FindingKind.all => const [],
    FindingKind.spelling => [?(await _valueOf(spellingProvider.future)).issue],
    FindingKind.contrast => [
      ?(await _valueOf(colorContrastProvider.future)).issue(projectPath),
    ],
    FindingKind.packages => await _packageIssues(projectPath),
    FindingKind.coverage => await _coverageIssues(),
    FindingKind.strings => (await _valueOf(
      projectOverviewProvider.future,
    )).code.stringIssues,
    FindingKind.deadCode => [
      ...await _codeIssues(kind),
      ?(await _valueOf(deadParametersProvider.future)).issue(projectPath),
    ],
    FindingKind.duplicateCode ||
    FindingKind.layers ||
    FindingKind.secrets ||
    FindingKind.codeStyle => await _codeIssues(kind),
  };

  /// The issues of [kind] fCheck finds.
  Future<List<QualityIssue>> _codeIssues(FindingKind kind) async {
    final overview = await _valueOf(projectOverviewProvider.future);
    return [
      for (final issue in overview.code.qualityIssues)
        if (FindingKind.ofDomain(issue.domain) == kind) issue,
    ];
  }

  /// What `dart analyze` finds, which only [FindingKind.all] lists: the
  /// agent's `diagnostics` reads it for a file or folder.
  Future<List<QualityIssue>> _diagnostics() async =>
      (await _valueOf(dartAnalysisProvider.future)).issues;

  /// What the health checks find in the project at [projectPath], which
  /// only [FindingKind.all] lists.
  Future<List<QualityIssue>> _healthIssues(String projectPath) async =>
      (await _valueOf(healthIndicatorsProvider.future)).issues(projectPath);

  /// The packages with a newer version, at risk, weak, then unused, of the
  /// project at [projectPath].
  Future<List<QualityIssue>> _packageIssues(String projectPath) async {
    final report = await _valueOf(packageUpdatesProvider.future);
    final risks = await _valueOf(packageRisksProvider.future);
    final dead = await _valueOf(deadPackagesProvider.future);
    return [
      ...report.updateIssues(
        projectPath,
        pubspecPath: ProjectPaths(projectPath).pubspec,
        lines: risks.lines,
      ),
      ...risks.issues(projectPath),
      ?dead.issue(projectPath),
    ];
  }

  /// What no test runs, as the last coverage report tells.
  ///
  /// Throws a [StateError] before the coverage is measured.
  Future<List<QualityIssue>> _coverageIssues() async {
    final report = await _valueOf(coverageProvider.future);
    if (!report.hasReport) throw StateError(TestStrings.measureCoverageFirst);
    return report.issues;
  }

  /// The result of the analysis [source] is the future of, waited for
  /// while it runs.
  ///
  /// Throws a [StateError] saying why it has none.
  Future<T> _valueOf<T extends Object>(
    ProviderListenable<Future<T?>> source,
  ) async {
    final T? value;
    try {
      value = await _ref.read(source);
    } on Object catch (error, stack) {
      // Any failure is the analysis's, an isolate's error included, which
      // the agent tells the model
      _logger.warning('An analysis failed', error, stack);
      throw StateError(ReadableError.describe(error));
    }
    return value ?? (throw StateError(EditorStrings.analysisEnded));
  }

  /// [issues], or, when they can't be told, the one issue saying that
  /// [title] did not run and why, so the model never takes it for a clean
  /// result.
  static Future<List<QualityIssue>> _toldWhenFailed(
    String title,
    Future<List<QualityIssue>> issues,
  ) async {
    try {
      return await issues;
    } on StateError catch (error) {
      return [
        QualityIssue(
          label: AppStrings.countedTitle(
            QualityStrings.titleDidNotRun(title),
            error.message,
          ),
          tone: StatusTone.info,
          aiVerb: null,
        ),
      ];
    }
  }
}
