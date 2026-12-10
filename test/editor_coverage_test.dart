import 'package:code_forge/code_forge.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/editor/editor_coverage.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const path = '/project/lib/a.dart';
  const coverage = FileCoverage(
    path: path,
    state: CoverageState.measured,
    lineHits: {1: 1, 2: 0},
    branchHits: {
      3: [1, 0],
    },
  );
  final colors = ColorScheme.fromSeed(seedColor: Colors.blue);
  late CodeForgeController controller;

  setUp(() => controller = CodeForgeController()..text = 'a\nb\nc\nd\n');

  test('marks each line never run or with a branch never entered, once', () {
    final marks = EditorCoverage(controller)
      ..show(coverage, isDirty: false, colors: colors);
    expect(controller.gutterDecorations.map((mark) => mark.startLine), [1, 2]);
    expect(
      controller.gutterDecorations.first.color,
      StatusTone.error.readableIn(colors),
    );
    expect(
      controller.gutterDecorations.last.color,
      StatusTone.warning.readableIn(colors),
    );

    marks.show(coverage, isDirty: false, colors: colors);
    expect(controller.gutterDecorations, hasLength(2));
  });

  test('marks nothing while the file has unsaved edits or is stale', () {
    final marks = EditorCoverage(controller)
      ..show(coverage, isDirty: false, colors: colors)
      ..show(coverage, isDirty: true, colors: colors);
    expect(controller.gutterDecorations, isEmpty);

    marks.show(
      const FileCoverage(path: path, state: CoverageState.stale),
      isDirty: false,
      colors: colors,
    );
    expect(controller.gutterDecorations, isEmpty);
  });

  test("the status bar tells the file's coverage or why it has none", () {
    expect(EditorCoverage.statusOf(null), isNull);
    expect(EditorCoverage.statusOf(coverage), (
      tone: StatusTone.error,
      label: 'Coverage 50%',
    ));
    expect(
      EditorCoverage.statusOf(
        const FileCoverage(path: path, state: CoverageState.notMeasured),
      )?.label,
      'Coverage not measured',
    );
  });

  testWidgets('showAfterFrame marks after the frame, once per change', (
    tester,
  ) async {
    /// Lays out a frame, running the callbacks after it.
    Future<void> frame() async {
      tester.binding.scheduleFrame();
      await tester.pump();
    }

    var active = true;
    final marks = EditorCoverage(controller);

    marks.showAfterFrame(
      coverage,
      isDirty: false,
      colors: colors,
      isActive: () => active,
    );
    expect(controller.gutterDecorations, isEmpty);
    await frame();
    expect(controller.gutterDecorations, hasLength(2));

    // The same coverage asks for nothing; a dirty file clears the marks,
    // unless the editor is gone by then
    marks.showAfterFrame(
      coverage,
      isDirty: false,
      colors: colors,
      isActive: () => active,
    );
    marks.showAfterFrame(
      coverage,
      isDirty: true,
      colors: colors,
      isActive: () => active,
    );
    active = false;
    await frame();
    expect(controller.gutterDecorations, hasLength(2));
  });
}
