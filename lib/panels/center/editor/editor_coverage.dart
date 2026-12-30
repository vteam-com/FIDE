import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/editor/gutter_marks.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// What a [CodeForge] editor marks of its file's coverage from the last
/// full test run: a bar at the gutter's edge beside each line the tests
/// never ran, in the error color, or ran without entering each of its
/// branches, in the warning color; nothing while the file changed since
/// the run or has unsaved edits, as its lines moved, and no popup, so the
/// code under the pointer stays in sight.
class EditorCoverage {
  /// Creates the marks [_code] shows.
  EditorCoverage(this._code);

  /// What the id of each mark starts with, telling them from other
  /// gutter decorations.
  static const String _idPrefix = 'coverage:';

  final CodeForgeController _code;

  /// The marks shown in the gutter.
  late final GutterMarks _marks = GutterMarks(_code);

  /// [show]s the marks after this frame, when [coverage], [isDirty] or
  /// [colors] changed since the last call; nothing once [isActive] says the
  /// editor is gone.
  void showAfterFrame(
    FileCoverage? coverage, {
    required bool isDirty,
    required ColorScheme colors,
    required bool Function() isActive,
  }) => _marks.showAfterFrame(
    (coverage, isDirty, colors),
    isActive: isActive,
    show: () => show(coverage, isDirty: isDirty, colors: colors),
  );

  /// Marks [coverage]'s lines never run, drawn in [colors], unless the
  /// file [isDirty]; clears the marks when [coverage] is null or not
  /// measured as the file is now.
  void show(
    FileCoverage? coverage, {
    required bool isDirty,
    required ColorScheme colors,
  }) {
    if (coverage == null ||
        coverage.state != CoverageState.measured ||
        isDirty) {
      _marks.replace(const []);
      return;
    }
    final marks = [
      for (final line in coverage.uncoveredLines)
        GutterDecoration(
          id: '$_idPrefix$line',
          startLine: line - 1,
          endLine: line - 1,
          type: GutterDecorationType.colorBar,
          color:
              (coverage.lineHits[line] == 0
                      ? StatusTone.error
                      : StatusTone.warning)
                  .readableIn(colors),
        ),
    ];
    _marks.replace(marks);
  }

  /// What the status bar says of [coverage]: the file's share of lines
  /// run, or why it has none; null for a file coverage doesn't count.
  static ({StatusTone tone, String label})? statusOf(FileCoverage? coverage) =>
      switch (coverage?.state) {
        null => null,
        CoverageState.stale => (
          tone: StatusTone.neutral,
          label: TestStrings.coverageStale,
        ),
        CoverageState.notMeasured => (
          tone: StatusTone.neutral,
          label: TestStrings.coverageNotMeasured,
        ),
        CoverageState.measured => (
          tone: coverage!.isComplete
              ? StatusTone.success
              : coverage.lineHits.values.any((hits) => hits == 0)
              ? StatusTone.error
              : StatusTone.warning,
          label: TestStrings.coveragePercent(coverage.percent.percent),
        ),
      };
}
