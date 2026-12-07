import 'package:fide/models/action_status.dart';
import 'package:fide/models/run_timing.dart';
import 'package:fide/widgets/action_time.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final start = DateTime(2026);

  /// Shows the time of an action at [status], its last run [timing],
  /// expected to take [expected], at [now].
  Future<void> show(
    WidgetTester tester,
    ActionStatus status, {
    RunTiming? timing,
    Duration? expected,
    required DateTime Function() now,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ActionTime(
          status: status,
          timing: timing,
          expected: expected,
          clock: now,
        ),
      ),
    ),
  );

  testWidgets('ticks while running, with the time left', (tester) async {
    var now = start.add(const Duration(seconds: 42));
    await show(
      tester,
      ActionStatus.running,
      timing: RunTiming(start),
      expected: const Duration(seconds: 90),
      now: () => now,
    );
    expect(find.text('0:42 · ~0:48 left'), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('0:43 · ~0:47 left'), findsOneWidget);
  });

  testWidgets('a run past its expected time shows both', (tester) async {
    await show(
      tester,
      ActionStatus.running,
      timing: RunTiming(start),
      expected: const Duration(seconds: 90),
      now: () => start.add(const Duration(seconds: 95)),
    );

    expect(find.text('1:35 / ~1:30'), findsOneWidget);
  });

  testWidgets('a first run shows only how long it has run', (tester) async {
    await show(
      tester,
      ActionStatus.running,
      timing: RunTiming(start),
      now: () => start.add(const Duration(seconds: 5)),
    );

    expect(find.text('0:05'), findsOneWidget);
  });

  testWidgets('a finished run shows how long it took', (tester) async {
    await show(
      tester,
      ActionStatus.error,
      timing: RunTiming(start, took: const Duration(seconds: 88)),
      expected: const Duration(seconds: 90),
      now: () => start,
    );

    expect(find.text('1:28'), findsOneWidget);
  });

  testWidgets('idle, shows how long the action should take', (tester) async {
    await show(
      tester,
      ActionStatus.idle,
      expected: const Duration(minutes: 2, seconds: 5),
      now: () => start,
    );
    expect(find.text('~2:05'), findsOneWidget);

    await show(tester, ActionStatus.idle, now: () => start);
    expect(find.byType(Text), findsNothing);
  });
}
