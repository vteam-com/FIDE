import 'package:fide/constants/app_strings.dart';

/// What closes a [CoverageGap]: the gaps of a kind close in one step of
/// the path to complete coverage, the cheapest kinds first.
enum CoverageGapKind {
  /// Code nothing uses: removing it closes the gap.
  unused('Unused code', AppStrings.removeDeadCode, removesLines: true),

  /// The app's entry point, `main`, which only the running app calls:
  /// leaving it out of the report closes the gap.
  entryPoint('Entry points', AppStrings.ignoreInCoverage, removesLines: true),

  /// A widget no test imports: a test pumping it closes most of the gap.
  untestedWidget('Widgets no test pumps', 'Write Widget Tests'),

  /// Code the tests reach but never run: a test running it closes the
  /// gap.
  untested('Code no test runs', AppStrings.writeTest);

  /// Creates the kind titled [title], closed by the action [actionLabel].
  const CoverageGapKind(
    this.title,
    this.actionLabel, {
    this.removesLines = false,
  });

  /// The label of the action closing the gaps of the kind.
  final String actionLabel;

  /// Whether closing a gap of the kind takes its lines out of the report,
  /// rather than running them.
  final bool removesLines;

  /// What the gaps of the kind are.
  final String title;
}
