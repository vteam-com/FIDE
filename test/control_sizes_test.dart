import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/diff_sides_box.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

/// The width of the diff laid out.
const double _diffWidth = 400;

/// The gutter between the diff's sides.
const double _gutter = 40;

/// The minimap after the diff's sides.
const double _minimap = 12;

void main() {
  /// A picker of two values, counting [count] entries each when given.
  Widget picker({int? count}) => Center(
    child: ChoiceButtons<bool>(
      values: const [true, false],
      selected: true,
      icon: (value) => Icon(value ? Icons.check : Icons.close),
      label: (value) => '$value',
      onSelected: (_) {},
      count: count == null ? null : (_) => count,
    ),
  );

  testWidgets('a picker is a compact control, its segments no wider than '
      'their glyphs need', (tester) async {
    await tester.pumpWidget(appOf(picker()));
    final size = tester.getSize(find.byType(SegmentedButton<bool>));
    expect(size.height, AppSize.compactControl);
    expect(
      size.width,
      (AppIconSize.medium + AppPadding.chipLabel.horizontal) * 2,
    );
  });

  testWidgets('a picker makes room for its counts', (tester) async {
    await tester.pumpWidget(appOf(picker(count: 12345)));
    expect(tester.takeException(), isNull);
    expect(find.text('12345'), findsNWidgets(2));
    expect(
      tester.getSize(find.byType(SegmentedButton<bool>)).height,
      AppSize.compactControl,
    );
  });

  testWidgets('a text field is a control tall, with a glyph or without, '
      'empty or not', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final icon in [null, Icons.search]) {
      for (final text in ['', 'query']) {
        controller.text = text;
        await tester.pumpWidget(
          appOf(
            Center(
              child: AppTextField(
                controller: controller,
                icon: icon,
                hintText: 'hint',
                clearable: true,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.getSize(find.byType(AppTextField)).height,
          AppSize.control,
          reason: 'icon $icon, text "$text"',
        );
      }
    }
  });

  testWidgets("a diff's names head their own sides", (tester) async {
    await tester.pumpWidget(
      appOf(
        const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: _diffWidth,
            child: DiffSidesBox(
              gutterWidth: _gutter,
              endWidth: _minimap,
              actions: [SizedBox.square(dimension: AppSize.compactControl)],
              child: Row(
                children: [
                  Expanded(child: Text('old side')),
                  VerticalDivider(width: AppBorderWidth.thin),
                  SizedBox(width: _gutter),
                  Expanded(child: Text('new side')),
                  SizedBox(width: _minimap),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // The box's header is inset; its sides start and end that much inside
    // the diff's, so the names are as far from their sides' starts
    final modified = tester.getRect(find.textContaining('Modified')).left;
    final side = tester.getRect(find.text('new side')).left;
    expect((modified - side).abs(), lessThanOrEqualTo(AppBorderWidth.thin));
  });
}
