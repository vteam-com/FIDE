import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/panel_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

/// Where the gap starts.
const double _gapTop = 100;

/// Height of the gap.
const double _gapHeight = 8;

void main() {
  testWidgets('paints around a gap, rounding the corners beside it', (
    tester,
  ) async {
    await tester.pumpWidget(
      appOf(
        const PanelSurface(
          child: Column(
            children: [
              SizedBox(height: _gapTop),
              PanelSurfaceGap(child: SizedBox(height: _gapHeight)),
            ],
          ),
        ),
      ),
    );
    final surface = find.byType(PanelSurface);
    const radius = Radius.circular(AppRadius.large);
    expect(
      surface,
      paints
        ..rrect(
          rrect: RRect.fromLTRBAndCorners(
            0,
            0,
            tester.getSize(surface).width,
            _gapTop,
            bottomLeft: radius,
            bottomRight: radius,
          ),
        )
        ..rrect(
          rrect: RRect.fromLTRBAndCorners(
            0,
            _gapTop + _gapHeight,
            tester.getSize(surface).width,
            tester.getSize(surface).height,
            topLeft: radius,
            topRight: radius,
          ),
        ),
    );
  });

  testWidgets('paints whole without a gap', (tester) async {
    await tester.pumpWidget(appOf(const PanelSurface()));
    final surface = find.byType(PanelSurface);
    expect(
      surface,
      paints..rrect(
        rrect: RRect.fromLTRBR(
          0,
          0,
          tester.getSize(surface).width,
          tester.getSize(surface).height,
          Radius.zero,
        ),
      ),
    );
  });
}
