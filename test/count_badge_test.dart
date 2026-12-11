import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/container_counter.dart';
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

  testWidgets('is the pending counter, which alone caps its count', (
    tester,
  ) async {
    await pumpBadge(tester, 1234);
    expect(find.byType(ContainerCounter), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(home: Center(child: ContainerCounter(count: 1234))),
    );
    expect(find.text('1234'), findsOneWidget);
  });

  testWidgets('shows nothing while zero', (tester) async {
    await pumpBadge(tester, 0);
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('a dot of work ready to go sits on the bottom end corner, '
      'beside a count', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: CountBadge(
            count: 2,
            dot: true,
            child: Icon(Icons.folder, size: AppIconSize.large),
          ),
        ),
      ),
    );
    final icon = tester.getRect(find.byIcon(Icons.folder));
    final dot = tester.getRect(find.byType(Container).last);

    expect(dot.size, const Size.square(AppSpacing.medium));
    expect(dot.bottom, icon.bottom);
    expect(dot.right, greaterThan(icon.right));
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('no dot unless asked', (tester) async {
    await pumpBadge(tester, 0);
    expect(find.byType(Container), findsNothing);
  });
}
