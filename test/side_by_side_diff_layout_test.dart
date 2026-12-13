import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/widgets/side_by_side_diff.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Width of the test's diff, narrow enough that [_longLine] overflows.
const double _diffWidth = 600;

/// Height of the test's diff.
const double _diffHeight = 300;

/// How far the tests drag the diff sideways.
const double _dragDistance = 200;

/// A line far wider than one side of the diff.
final String _longLine = 'long ${'word ' * 20}end';

/// Pumps a diff of a short file against one whose line 2 is [_longLine].
Future<void> _pumpDiff(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: _diffWidth,
          height: _diffHeight,
          child: SideBySideDiff(
            oldText: 'one\ntwo\nthree',
            newText: 'one\n$_longLine\nthree',
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('lines too wide for their side scroll sideways', (tester) async {
    await _pumpDiff(tester);
    final line = find.text(_longLine);
    final number = find.text('3').last;
    final lineBefore = tester.getTopLeft(line).dx;
    final numberBefore = tester.getTopLeft(number).dx;

    await tester.drag(line, const Offset(-_dragDistance, 0));
    await tester.pump();

    expect(tester.getTopLeft(line).dx, lessThan(lineBefore));
    // The line numbers stay put
    expect(tester.getTopLeft(number).dx, numberBefore);
  });

  testWidgets('Wrap Lines wraps long lines in taller rows', (tester) async {
    await _pumpDiff(tester);
    final line = find.text(_longLine);
    expect(tester.getSize(line).height, lessThan(AppSize.diffRowHeight));

    await tester.tap(find.byTooltip('${AppStrings.wrapLines} (OFF)'));
    await tester.pump();

    expect(find.byTooltip('${AppStrings.wrapLines} (ON)'), findsOneWidget);
    final wrapped = tester.getRect(line);
    expect(wrapped.height, greaterThan(AppSize.diffRowHeight));
    // The next row starts right below the whole wrapped line
    final next = tester.getTopLeft(find.text('three').last).dy;
    expect(next, greaterThanOrEqualTo(wrapped.bottom));
    expect(next, lessThan(wrapped.bottom + AppSize.diffRowHeight));
  });

  testWidgets('Discard Change shows on each change and hands its edit', (
    tester,
  ) async {
    const oldText = 'one\ntwo\nthree\nfour';
    const newText = 'one\nTWO\nthree\nfour\nfive';
    final discarded = <TextEdit>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: _diffWidth,
            height: _diffHeight,
            child: SideBySideDiff(
              oldText: oldText,
              newText: newText,
              onDiscardChange: discarded.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final buttons = find.byTooltip(AppStrings.discardChange);
    expect(buttons, findsNWidgets(2));

    await tester.tap(buttons.last);

    expect(TextEdit.applyAll(newText, discarded), 'one\nTWO\nthree\nfour');
  });

  testWidgets('no Discard Change without a handler', (tester) async {
    await _pumpDiff(tester);

    expect(find.byTooltip(AppStrings.discardChange), findsNothing);
  });
}
