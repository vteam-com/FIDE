import 'package:fide/widgets/leading_center_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Width of the row the tests lay out.
const double _rowWidth = 400;

/// Height of the row the tests lay out.
const double _rowHeight = 40;

/// Width of the centered child.
const double _centerWidth = 100;

/// Gap kept between the two.
const double _spacing = 10;

/// Width of the extra child after the centered one.
const double _extraWidth = 50;

const Key _leading = Key('leading');
const Key _center = Key('center');
const Key _extra = Key('extra');

/// Pumps a row of a [leadingWidth] wide child, then the centered one,
/// then an extra one when [withExtra].
Future<void> _pumpRow(
  WidgetTester tester,
  double leadingWidth, {
  bool withExtra = false,
}) =>
    tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: _rowWidth,
            height: _rowHeight,
            child: LeadingCenterRow(
              spacing: _spacing,
              leading: SizedBox(
                key: _leading,
                width: leadingWidth,
                height: _rowHeight,
              ),
              center: const SizedBox(
                key: _center,
                width: _centerWidth,
                height: _rowHeight,
              ),
              extra: withExtra
                  ? const SizedBox(
                      key: _extra,
                      width: _extraWidth,
                      height: _rowHeight,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('centers its child in the room the leading one leaves', (
    tester,
  ) async {
    const leadingWidth = 90.0;
    await _pumpRow(tester, leadingWidth);

    const start = leadingWidth + _spacing;
    const free = _rowWidth - start - _centerWidth;
    expect(tester.getTopLeft(find.byKey(_leading)).dx, 0);
    expect(tester.getTopLeft(find.byKey(_center)).dx, start + free / 2);
  });

  testWidgets('narrows the leading child, never the centered one', (
    tester,
  ) async {
    await _pumpRow(tester, _rowWidth);

    expect(tester.getSize(find.byKey(_center)).width, _centerWidth);
    expect(
      tester.getSize(find.byKey(_leading)).width,
      _rowWidth - _centerWidth - _spacing,
    );
    expect(tester.getTopRight(find.byKey(_center)).dx, _rowWidth);
  });

  testWidgets('centers the extra child with the centered one while the '
      'leading one keeps its width', (tester) async {
    const leadingWidth = 90.0;
    await _pumpRow(tester, leadingWidth, withExtra: true);

    const start = leadingWidth + _spacing;
    const shown = _centerWidth + _spacing + _extraWidth;
    const centerX = start + (_rowWidth - start - shown) / 2;
    expect(tester.getTopLeft(find.byKey(_center)).dx, centerX);
    expect(
      tester.getTopLeft(find.byKey(_extra)).dx,
      centerX + _centerWidth + _spacing,
    );
    expect(tester.getSize(find.byKey(_leading)).width, leadingWidth);
  });

  testWidgets('hides the extra child before narrowing the leading one', (
    tester,
  ) async {
    // Fits beside the centered child, not beside both
    const leadingWidth = _rowWidth - _centerWidth - _spacing - _extraWidth;
    await _pumpRow(tester, leadingWidth, withExtra: true);

    // The centered child alone, midway in the room the leading one leaves
    const start = leadingWidth + _spacing;
    expect(tester.getSize(find.byKey(_leading)).width, leadingWidth);
    expect(
      tester.getTopLeft(find.byKey(_center)).dx,
      start + (_rowWidth - start - _centerWidth) / 2,
    );
    expect(find.byKey(_extra).hitTestable(), findsNothing);
  });
}
