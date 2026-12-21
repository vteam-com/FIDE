import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// What closes a [CoverageGap]: the gaps of a kind close in one step of
/// the path to complete coverage, the cheapest kinds first.
enum CoverageGapKind {
  /// Code nothing uses: removing it closes the gap.
  unused(
    TestStrings.unusedCode,
    AppStrings.removeDeadCode,
    AppIcon.delete,
    removesLines: true,
  ),

  /// The app's entry point, `main`, which only the running app calls:
  /// leaving it out of the report closes the gap.
  entryPoint(
    TestStrings.entryPoints,
    TestStrings.ignoreInCoverage,
    AppIcon.ignore,
    removesLines: true,
  ),

  /// A widget no test imports: a test pumping it closes most of the gap.
  untestedWidget(
    TestStrings.widgetsNoTestPumps,
    TestStrings.writeWidgetTests,
    AppIcon.fix,
  ),

  /// Code the tests reach but never run: a test running it closes the
  /// gap.
  untested(TestStrings.codeNoTestRuns, AppStrings.writeTest, AppIcon.ai);

  /// Creates the kind titled [title], closed by the action [actionLabel],
  /// whose glyph is [actionIcon].
  const CoverageGapKind(
    this.title,
    this.actionLabel,
    this.actionIcon, {
    this.removesLines = false,
  });

  /// The glyph of the action closing the gaps of the kind: the AI's when
  /// the AI writes it, else the fix code makes, or what it does.
  final IconData actionIcon;

  /// The label of the action closing the gaps of the kind.
  final String actionLabel;

  /// Whether one action closes every gap of the kind at once, as a step
  /// of the path to complete coverage; the gaps no test runs each take
  /// their own Write Test, as the AI writes each test.
  bool get closesAtOnce => this != untested;

  /// Whether closing a gap of the kind takes its lines out of the report,
  /// rather than running them.
  final bool removesLines;

  /// What the gaps of the kind are.
  final String title;
}
