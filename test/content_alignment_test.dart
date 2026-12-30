import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/app_dialog.dart';
import 'package:fide/widgets/hover_fill.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/row_outset.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:fide/widgets/surface_header_band.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'notifier_container.dart';
import 'widget_test_support.dart';

void main() {
  const heading = Text('heading');
  const glyph = Icon(Icons.abc);
  const row = TreeRow(icon: glyph, name: 'row');

  double leftOf(WidgetTester tester, Finder finder) =>
      tester.getRect(finder).left;

  /// Expects the row's glyph to start where the heading does, its fill
  /// reaching a row's inset further at both sides.
  void expectAligned(WidgetTester tester) {
    expect(tester.takeException(), isNull);
    final start = leftOf(tester, find.text('heading'));
    expect(leftOf(tester, find.byIcon(Icons.abc)), start);
    expect(leftOf(tester, find.byType(HoverFill)), start - RowOutset.reach);
  }

  const content = Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [heading, row],
  );

  testWidgets('a row lines up with the text beside it in a panel', (
    tester,
  ) async {
    await tester.pumpWidget(
      appOf(const PanelScrollView(children: [heading, row])),
    );
    expectAligned(tester);
  });

  testWidgets('and in a section, nested or not', (tester) async {
    const section = SectionPanel(
      title: 'section',
      isExpanded: true,
      child: content,
    );
    await tester.pumpWidget(appOf(const PanelScrollView(children: [section])));
    expectAligned(tester);

    await tester.pumpWidget(
      appOf(
        const PanelScrollView(
          children: [
            SectionPanel(title: 'outer', isExpanded: true, child: section),
          ],
        ),
      ),
    );
    expectAligned(tester);
  });

  testWidgets('and in a list or a dialog, which clip what they show', (
    tester,
  ) async {
    await tester.pumpWidget(
      appOf(
        const PanelScrollView(
          children: [
            heading,
            SectionList([row]),
          ],
        ),
      ),
    );
    expectAligned(tester);
    expect(
      tester.getRect(find.byType(ListView)).left,
      leftOf(tester, find.byType(HoverFill)),
    );

    await tester.pumpWidget(
      appOf(const AppDialog(title: Text('title'), content: content)),
    );
    expectAligned(tester);
  });

  testWidgets('a row filling its pane keeps its own inset', (tester) async {
    await pumpApp(
      tester,
      const SplitPanes(
        id: 'alignment',
        panes: [
          SplitPane.section(
            'pane',
            SectionPanel(title: 'pane', isExpanded: true, child: row),
          ),
        ],
      ),
      container: testContainer(),
    );
    await tester.pump();
    expect(leftOf(tester, find.byType(HoverFill)), 0);
    expect(leftOf(tester, find.byIcon(Icons.abc)), AppPadding.listItem.left);
  });

  testWidgets('sections are headed alike with buttons or without', (
    tester,
  ) async {
    await tester.pumpWidget(
      appOf(
        const PanelScrollView(
          children: [
            SectionPanel(title: 'plain'),
            SectionPanel(
              title: 'with a button',
              rightWidget: SizedBox.square(dimension: AppSize.compactControl),
            ),
          ],
        ),
      ),
    );
    final bands = find.byType(SurfaceHeaderBand);
    expect(tester.getSize(bands.first).height, AppSize.sectionHeaderHeight);
    expect(tester.getSize(bands.last).height, AppSize.sectionHeaderHeight);
  });
}
