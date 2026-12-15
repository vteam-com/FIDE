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

const Key _leading = Key('leading');
const Key _center = Key('center');

/// Pumps a row of a [leadingWidth] wide child, then the centered one.
Future<void> _pumpRow(WidgetTester tester, double leadingWidth) =>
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
}
