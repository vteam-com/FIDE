import 'dart:io';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/precedence.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/dead_parameter.dart';
import 'package:fide/models/dead_parameter_kind.dart';
import 'package:fide/models/dead_parameter_report.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/resolved_code_runner.dart';
import 'package:fide/services/resolved_units.dart';
import 'package:path/path.dart' as p;

part 'dead_parameter_analyzer.call_collector.dart';
part 'dead_parameter_analyzer.call_site.dart';
part 'dead_parameter_analyzer.candidate.dart';
part 'dead_parameter_analyzer.fix_planner.dart';
part 'dead_parameter_analyzer.layers.dart';
part 'dead_parameter_analyzer.use_inliner.dart';
part 'dead_parameter_analyzer.value_code.dart';

/// Finds the dead parameters of a Dart project: the parameters of its own
/// functions, methods and constructors that every call gives the same
/// value, none (its default) or one constant, so the choice they offer is
/// never made. Each comes with the fix removing it: its value written
/// where the function reads it, and the argument dropped from each call.
///
/// It reads the project's code resolved, as only the resolved code tells
/// which function a call reaches and which value is a constant: the calls
/// in `lib` and the tests count, so a parameter a test passes another
/// value, a seam the test uses, is kept. A function is never judged when
/// a call may hide: one passed as a value (a tear-off), one overriding or
/// overridden, a constructor a subclass calls implicitly or a redirect
/// forwards to; nor, in a package for others, its public API, which other
/// packages call: whatever its libraries outside `lib/src` export, but
/// what is `@internal` or `@visibleForTesting`. A parameter the function
/// never reads is fCheck's dead code finding, not this one.
///
/// A parameter is skipped, as in fCheck, when its line, or its
/// function's, ends with `// ignore: fcheck_dead_parameter` or follows
/// that comment alone on its line, and a whole file when that comment is
/// among the comments it starts with.
///
/// Evaluation: FIDE finds these itself for now; once they prove useful,
/// the analysis moves into fCheck.
class DeadParameterAnalyzer {
  /// Creates a stateless analyzer.
  const DeadParameterAnalyzer();

  /// The name an `// ignore:` comment gives to skip the analyzer, in
  /// fCheck's naming.
  static const String ignoreName = 'fcheck_dead_parameter';

  /// Fewest calls in `lib` passing a parameter the same constant for it
  /// to count as dead: one call alone always passes one value.
  static const int minSameValueCalls = 2;

  /// The folders of a project whose calls count: its code, its tests and
  /// its tools.
  static const List<String> _folders = [
    ProjectPaths.libFolder,
    ProjectPaths.testFolder,
    ProjectPaths.integrationTestFolder,
    'bin',
    'tool',
  ];

  /// Finds the dead parameters of the project at [projectPath], its code
  /// resolved off the UI thread by [runner].
  Future<DeadParameterReport> analyze(
    String projectPath,
    ResolvedCodeRunner runner,
  ) => runner.runResolved((units) => analyzeResolved(projectPath, units));

  /// The dead parameters of the project at [projectPath], its code
  /// resolved by [units]: collects every call of the project's functions,
  /// judges their parameters, then plans the fix of each function with
  /// dead ones from its declaration.
  static Future<DeadParameterReport> analyzeResolved(
    String projectPath,
    ResolvedUnits units,
  ) async {
    final folders = [
      for (final folder in _folders)
        if (Directory(p.join(projectPath, folder)).existsSync())
          p.join(projectPath, folder),
    ];
    if (!folders.contains(p.join(projectPath, ProjectPaths.libFolder))) {
      return DeadParameterReport.none;
    }
    final collector = _CallCollector(projectPath, isApp: _isApp(projectPath));
    for (final path in units.dartFilesUnder(folders)) {
      if (await units.unitOf(path) case final result?) {
        collector.collect(result);
      }
    }
    return _report(
      projectPath,
      collector.candidates(),
      _Layers(ImportGraph(collector.edges), collector.packageName),
      units,
    );
  }

  /// The report of [candidates], each function's declaration, resolved
  /// by [units], read again to find where it reads its parameters and
  /// plan its fix, refused when it would add an issue to [layers].
  static Future<DeadParameterReport> _report(
    String projectPath,
    List<_Candidate> candidates,
    _Layers layers,
    ResolvedUnits units,
  ) async {
    final byFunction = <_Callable, List<_Candidate>>{};
    for (final candidate in candidates) {
      (byFunction[candidate.callable] ??= []).add(candidate);
    }
    final parameters = <DeadParameter>[];
    final fixes = <String, SourceFix>{};
    for (final MapEntry(key: callable, value: dead) in byFunction.entries) {
      final result = await units.unitOf(callable.declarationPath!);
      if (result == null) continue;
      final planned = _FixPlanner(
        projectPath,
        result,
        layers,
      ).plan(callable, dead);
      if (planned == null) continue;
      parameters.addAll(planned.parameters);
      if (planned.fix case final fix?) {
        fixes[planned.parameters.first.functionKey] = fix;
      }
    }
    parameters.sort(
      (a, b) => a.location.path == b.location.path
          ? a.location.line.compareTo(b.location.line)
          : a.location.path.compareTo(b.location.path),
    );
    return DeadParameterReport(parameters: parameters, fixes: fixes);
  }

  /// Whether the project at [projectPath] is an app (`publish_to: none`),
  /// whose callers are all in the project; true without a pubspec.
  static bool _isApp(String projectPath) {
    final content = ProjectConfigReader.readIfExistsSync(
      ProjectPaths(projectPath).pubspec,
    );
    return content == null || Pubspec.parse(content).isApp;
  }
}
