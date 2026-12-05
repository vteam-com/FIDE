import 'dart:io';

import 'package:fide/models/coverage_hints.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/coverage_analyzer.gap_finder.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:path/path.dart' as p;

/// Reads a project's coverage from the last `flutter test --coverage`
/// report into a [CoverageReport]: each hand-written Dart file of `lib`
/// ([sourceFiles]) with the hits the report holds for it, flagged when it
/// changed after the report or no test run loaded it.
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
    final gapFinder = CoverageGapFinder(hints);
    final lcov = File(ProjectPaths(projectPath).coverageLcov);
    final measuredAt = lcov.existsSync() ? lcov.lastModifiedSync() : null;
    final records = {
      if (measuredAt != null)
        for (final record in LcovRecord.parseAll(lcov.readAsStringSync()))
          p.normalize(p.join(projectPath, record.path)): record,
    };
    // A report a run with the harness wrote holds every library it loaded
    // but those with nothing to cover
    final loaded = measuredAt == null
        ? const <String>{}
        : CoverageHarness.loadedIn(projectPath);
    final files = <FileCoverage>[];
    var ignoredPlaces = 0;
    for (final path in sourceFiles(projectPath)) {
      final content = File(path).readAsStringSync();
      final ignores = _ignoreComment
          .allMatches(content)
          .map((match) => match.group(1))
          .toList();
      ignoredPlaces += ignores.length;
      // flutter test leaves such a file out of the report
      if (ignores.contains(_ignoreFile)) continue;
      final record = records[path];
      final coverage = FileCoverage(
        path: path,
        state: record == null && !_isLoaded(path, content, loaded)
            ? CoverageState.notMeasured
            : File(path).lastModifiedSync().isAfter(measuredAt!)
            ? CoverageState.stale
            : CoverageState.measured,
        lineHits: record?.lineHits ?? const {},
        branchHits: record?.branchHits ?? const {},
      );
      files.add(
        coverage.state == CoverageState.measured
            ? coverage.withGaps(
                gapFinder.gapsOf(path, content, coverage.uncoveredLines),
              )
            : coverage,
      );
    }
    return CoverageReport(
      rootPath: projectPath,
      measuredAt: measuredAt,
      files: files,
      ignoredPlaces: ignoredPlaces,
    );
  }

  /// What a part file's `part of` directive names, in group 1.
  static final RegExp _partOf = RegExp(r"^part of '([^']+)';", multiLine: true);

  /// Whether [loaded], the libraries a run loaded, hold [content], the
  /// file at [path]: it or the library it is a part of.
  static bool _isLoaded(String path, String content, Set<String> loaded) {
    if (loaded.contains(path)) return true;
    final library = _partOf.firstMatch(content)?.group(1);
    return library != null &&
        loaded.contains(p.normalize(p.join(p.dirname(path), library)));
  }

  /// The hand-written Dart files of the `lib` folder of the project at
  /// [projectPath], normalized and in order, leaving out generated code
  /// and the skipped folders; none without `lib`.
  static List<String> sourceFiles(String projectPath) =>
      ParsedSourceFile.handWritten(projectPath, const [ProjectPaths.libFolder]);
}
