import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/count_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpBadge(WidgetTester tester, int count) => tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: CountBadge(
          count: count,
          child: const Icon(Icons.folder, size: AppIconSize.large),
        ),
      ),
    ),
  );

  testWidgets('sits past the icon, overlapping it only by a hair', (
    tester,
  ) async {
    await pumpBadge(tester, 13);
    final icon = tester.getRect(find.byIcon(Icons.folder));
    final badge = tester.getRect(find.text('13'));
    expect(badge.left, greaterThanOrEqualTo(icon.right - AppSpacing.micro));
    expect(badge.top, lessThan(icon.top));
  });

  testWidgets('caps a large count at 99+', (tester) async {
    await pumpBadge(tester, 1234);
    expect(find.text('99+'), findsOneWidget);
  });

  testWidgets('shows nothing while zero', (tester) async {
    await pumpBadge(tester, 0);
    expect(find.byType(Text), findsNothing);
  });
}
