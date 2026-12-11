import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';

/// One step of the path to complete coverage: closing every gap of a
/// [kind], and the line coverage it leads to.
class CoverageStep {
  /// Creates the step closing [gaps], of [kind].
  const CoverageStep({
    required this.kind,
    required this.gaps,
    required this.lines,
    required this.percentAfter,
  });

  /// The gaps the step closes, in the order of the files.
  final List<CoverageGap> gaps;

  /// What closes the gaps.
  final CoverageGapKind kind;

  /// The never-run lines the step runs or takes out of the report.
  final int lines;

  /// The line coverage after this step and those before it, in percent;
  /// a test may run fewer lines than its gaps hold.
  final int percentAfter;

  /// The files the step changes or tests, in order.
  Set<String> get files => {for (final gap in gaps) gap.location.path};
}
