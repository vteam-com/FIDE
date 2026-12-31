import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/coverage_hints.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/coverage_analyzer.gap_finder.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:fide/services/coverage_times.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/preview_scanner.dart';
import 'package:fide/services/widget_kinds.dart';
import 'package:path/path.dart' as p;

/// Reads a project's coverage from the last `flutter test --coverage`
/// report into a [CoverageReport]: each hand-written Dart file of `lib`
/// ([sourceFiles]) with the hits the report holds for it, but for its
/// widget previews, which no test is meant to run, flagged when it changed
/// after the report or no test run loaded it.
///
/// Written as fCheck's analyzers are, plain Dart reading files
/// synchronously, so run it with `Isolate.run`.
class CoverageAnalyzer {
  /// Creates the analyzer.
  const CoverageAnalyzer();

  /// A comment leaving code out of the coverage report, as `flutter test`
  /// reads them: the kind after the dash.
  static final RegExp _ignoreComment = RegExp(
    r'//\s*coverage:ignore-(file|line|start)\b',
  );

  /// The kind of [_ignoreComment] leaving out its whole file.
  static const String _ignoreFile = 'file';

  /// The coverage of the project at [projectPath], its gaps sorted with
  /// [hints].
  CoverageReport analyze(
    String projectPath, {
    CoverageHints hints = const CoverageHints(),
  }) {
    final times = CoverageTimes.readIn(projectPath);
    final measuredAt = times?.report;
    final records = {
      if (times != null)
        for (final record in LcovRecord.parseAll(
          File(ProjectPaths(projectPath).coverageLcov).readAsStringSync(),
        ))
          p.normalize(p.join(projectPath, record.path)): record,
    };
    // A report a run with the harness wrote holds every library it loaded
    // but those with nothing to cover
    final loaded = measuredAt == null
        ? const <String>{}
        : CoverageHarness.loadedIn(projectPath);
    final contents = {
      for (final path in sourceFiles(projectPath))
        path: File(path).readAsStringSync(),
    };
    // Parsed once, for the gaps and the part files, when there is a report
    final units = measuredAt == null
        ? const <String, CompilationUnit>{}
        : _parseAll(contents);
    final gapFinder = CoverageGapFinder(
      hints,
      kinds: WidgetKinds.ofUnits(units.values),
    );
    final files = <FileCoverage>[];
    var ignoredPlaces = 0;
    for (final MapEntry(key: path, value: content) in contents.entries) {
      final ignores = _ignoreComment
          .allMatches(content)
          .map((match) => match.group(1))
          .toList();
      ignoredPlaces += ignores.length;
      // flutter test leaves such a file out of the report
      if (ignores.contains(_ignoreFile)) continue;
      final record = records[path];
      final unit = units[path];
      final previews = unit == null || record == null
          ? const <int>{}
          : PreviewScanner.linesOf(unit);
      final coverage = FileCoverage(
        path: path,
        state: _stateOf(
          projectPath,
          path,
          times,
          isLoaded: record != null || _isLoaded(path, unit, loaded),
        ),
        lineHits: _without(previews, record?.lineHits ?? const {}),
        branchHits: _without(previews, record?.branchHits ?? const {}),
      );
      files.add(
        coverage.state == CoverageState.measured
            ? coverage.withGaps(
                gapFinder.gapsOf(path, unit!, coverage.uncoveredLines),
              )
            : coverage,
      );
    }
    return CoverageReport(
      rootPath: projectPath,
      measuredAt: measuredAt,
      measuredAgain: times?.againCount ?? 0,
      files: files,
      ignoredPlaces: ignoredPlaces,
    );
  }

  /// [byLine] without [lines].
  static Map<int, T> _without<T>(Set<int> lines, Map<int, T> byLine) =>
      lines.isEmpty
      ? byLine
      : {
          for (final MapEntry(key: line, :value) in byLine.entries)
            if (!lines.contains(line)) line: value,
        };

  /// [contents], Dart files by path, parsed.
  static Map<String, CompilationUnit> _parseAll(Map<String, String> contents) =>
      {
        for (final MapEntry(key: path, value: content) in contents.entries)
          path: parseDart(content).unit,
      };

  /// The state of the file at [path] of the project at [projectPath] in
  /// the report measured at [times], which loaded it when [isLoaded] or
  /// measured it since: stale when it changed after.
  static CoverageState _stateOf(
    String projectPath,
    String path,
    CoverageTimes? times, {
    required bool isLoaded,
  }) => times == null || !(isLoaded || times.measuredAgain(projectPath, path))
      ? CoverageState.notMeasured
      : times.isStale(projectPath, path)
      ? CoverageState.stale
      : CoverageState.measured;

  /// The hand-written files of `lib` of the project at [projectPath] that
  /// changed after the report measured them, or are new since; none
  /// without a report.
  static List<String> staleIn(String projectPath) {
    final times = CoverageTimes.readIn(projectPath);
    return [
      if (times != null)
        for (final path in sourceFiles(projectPath))
          if (times.isStale(projectPath, path)) path,
    ];
  }

  /// Whether [loaded], the libraries a run loaded, hold [unit], the
  /// parsed file at [path]: it or the library it is a part of.
  static bool _isLoaded(
    String path,
    CompilationUnit? unit,
    Set<String> loaded,
  ) {
    if (loaded.contains(path)) return true;
    final uri = unit == null ? null : partOfUriIn(unit);
    final library = uri == null ? null : relativeFileOfUri(uri, from: path);
    return library != null && loaded.contains(library);
  }

  /// The hand-written Dart files of the `lib` folder of the project at
  /// [projectPath], normalized and in order, leaving out generated code
  /// and the skipped folders; none without `lib`.
  static List<String> sourceFiles(String projectPath) =>
      ParsedSourceFile.handWritten(projectPath, const [ProjectPaths.libFolder]);
}
