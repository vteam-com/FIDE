import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/coverage_step.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/percent_of.dart';
import 'package:path/path.dart' as p;

/// The coverage of a project's hand-written code in `lib`, read from the
/// last `flutter test --coverage` report: every such file, the ones no test
/// run loaded counted apart, the ones changed since flagged, and generated
/// code left out, as no one tests it by hand.
///
/// Complete means every instrumented line ran and every branch was
/// entered, but the code a `// coverage:ignore-…` comment leaves out,
/// whose places [ignoredPlaces] counts so it shows.
///
/// Its sums, gaps and steps are worked out once, as the views and the
/// editor read them at each rebuild.
class CoverageReport {
  /// Creates the report of the project at [rootPath].
  CoverageReport({
    required this.rootPath,
    required this.measuredAt,
    this.files = const [],
    this.ignoredPlaces = 0,
  });

  /// The hand-written Dart files of `lib`, by path.
  final List<FileCoverage> files;

  /// The `// coverage:ignore-…` comments leaving code out of the report:
  /// each `ignore-file`, `ignore-line` and `ignore-start`.
  final int ignoredPlaces;

  /// When the report was written; null when the project has none.
  final DateTime? measuredAt;

  /// The project folder.
  final String rootPath;

  /// Branches the tests entered, in the files measured.
  late final int branchesHit = _sum((file) => file.branchesHit);

  /// Instrumented branches of the files measured.
  late final int branchesFound = _sum((file) => file.branchesFound);

  /// Share of [branchesFound] the tests entered, in percent.
  int get branchPercent => percentOf(branchesHit, branchesFound);

  /// The declarations of the files measured whose lines never ran, in
  /// the order of the files.
  late final List<CoverageGap> gaps = List.unmodifiable([
    for (final file in files) ...file.gaps,
  ]);

  /// Whether the project has a report.
  bool get hasReport => measuredAt != null;

  /// Whether every file is measured as it is now and complete.
  bool get isComplete =>
      hasReport &&
      files.every(
        (file) => file.state == CoverageState.measured && file.isComplete,
      );

  /// Lines the tests ran, in the files measured.
  late final int linesHit = _sum((file) => file.linesHit);

  /// Instrumented lines of the files measured.
  late final int linesFound = _sum((file) => file.linesFound);

  /// The files no test run loaded, so the report holds none of their
  /// lines.
  List<FileCoverage> get notMeasured => _inState(CoverageState.notMeasured);

  /// Share of [linesFound] the tests ran, in percent.
  int get percent => percentOf(linesHit, linesFound);

  /// The path to complete coverage: a step for each kind of gap there is,
  /// the cheapest first, each with the line coverage it leads to.
  late final List<CoverageStep> steps = _steps();

  /// The files by path, for [fileAt].
  late final Map<String, FileCoverage> _byPath = {
    for (final file in files) file.path: file,
  };

  /// Works [steps] out.
  List<CoverageStep> _steps() {
    final byPath = _byPath;
    var found = linesFound;
    var hit = linesHit;
    final steps = <CoverageStep>[];
    for (final kind in CoverageGapKind.values) {
      final ofKind = [
        for (final gap in gaps)
          if (gap.kind == kind) gap,
      ];
      if (ofKind.isEmpty) continue;
      // Line coverage doesn't count a line only starting a branch
      final lines = ofKind.fold(
        0,
        (sum, gap) =>
            sum +
            gap.lines
                .where((line) => byPath[gap.location.path]?.lineHits[line] == 0)
                .length,
      );
      if (kind.removesLines) {
        found -= lines;
      } else {
        hit += lines;
      }
      steps.add(
        CoverageStep(
          kind: kind,
          gaps: ofKind,
          lines: lines,
          percentAfter: percentOf(hit, found),
        ),
      );
    }
    return steps;
  }

  /// The gaps a test would close, for a [request] to improve coverage:
  /// those it names, by their name or their file's, first, then those
  /// whose test runs the most lines.
  List<CoverageGap> gapsToTest(String request) {
    bool isNamed(CoverageGap gap) =>
        request.contains(p.basename(gap.location.path)) ||
        request.contains(gap.name);
    int rank(CoverageGap gap) => isNamed(gap) ? 0 : 1;
    return [
      for (final gap in gaps)
        if (gap.kind == CoverageGapKind.untested) gap,
    ]..sort(
      (a, b) => switch (rank(a).compareTo(rank(b))) {
        0 => b.lines.length.compareTo(a.lines.length),
        final order => order,
      },
    );
  }

  /// The files changed after the report measured them.
  List<FileCoverage> get stale => _inState(CoverageState.stale);

  /// The coverage of the file at [path]; null when it is no hand-written
  /// file of `lib`.
  FileCoverage? fileAt(String path) => _byPath[path];

  /// The files in [state].
  List<FileCoverage> _inState(CoverageState state) => [
    for (final file in files)
      if (file.state == state) file,
  ];

  /// [count] summed over the files the report holds.
  int _sum(int Function(FileCoverage file) count) => files
      .where((file) => file.state != CoverageState.notMeasured)
      .fold(0, (sum, file) => sum + count(file));
}
