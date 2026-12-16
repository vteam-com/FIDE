import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_state.dart';

/// What the last coverage report says of one hand-written Dart file of
/// `lib`: how many times the tests ran each of its lines and entered each
/// of its branches, and whether that still holds for the file today.
/// Its counts are worked out once, as the editor's status bar reads them
/// at each caret move.
class FileCoverage {
  /// Creates the coverage of the file at [path].
  FileCoverage({
    required this.path,
    required this.state,
    this.lineHits = const {},
    this.branchHits = const {},
    this.gaps = const [],
  });

  /// For each 1-based line starting branches, how many times the tests
  /// entered each of them.
  final Map<int, List<int>> branchHits;

  /// The declarations holding [uncoveredLines], in the order of the file;
  /// none while the file is stale, as its lines moved.
  final List<CoverageGap> gaps;

  /// How many times the tests ran each instrumented 1-based line.
  final Map<int, int> lineHits;

  /// Absolute path of the file.
  final String path;

  /// Whether the report measured the file as it is now.
  final CoverageState state;

  /// Branches the tests entered.
  late final int branchesHit = branchHits.values.fold(
    0,
    (sum, taken) => sum + taken.where((count) => count > 0).length,
  );

  /// Instrumented branches.
  late final int branchesFound = branchHits.values.fold(
    0,
    (sum, taken) => sum + taken.length,
  );

  /// Whether every instrumented line ran and every branch was entered.
  bool get isComplete => uncoveredLines.isEmpty;

  /// Lines the tests ran.
  late final int linesHit = lineHits.values.where((hits) => hits > 0).length;

  /// Instrumented lines.
  int get linesFound => lineHits.length;

  /// Share of [linesFound] the tests ran, in percent.
  int get percent => percentOf(linesHit, linesFound);

  /// The 1-based lines that never ran or start a branch never entered,
  /// in order.
  late final List<int> uncoveredLines = List.unmodifiable(
    {
      for (final MapEntry(key: line, value: hits) in lineHits.entries)
        if (hits == 0) line,
      for (final MapEntry(key: line, value: taken) in branchHits.entries)
        if (taken.any((count) => count == 0)) line,
    }.toList()..sort(),
  );

  /// This coverage with [gaps].
  FileCoverage withGaps(List<CoverageGap> gaps) => FileCoverage(
    path: path,
    state: state,
    lineHits: lineHits,
    branchHits: branchHits,
    gaps: gaps,
  );

  /// [hit] of [found] in percent, rounded down so that only everything
  /// reads as complete; [AppMetric.percent] when nothing is to be found.
  static int percentOf(int hit, int found) =>
      found == 0 ? AppMetric.percent : hit * AppMetric.percent ~/ found;
}
