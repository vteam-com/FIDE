import 'package:fide/models/action_status.dart';
import 'package:fide/widgets/action_list.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The one line of the action's details.
const String _detail = 'Runs every test';

void main() {
  /// Shows a Run Tests action at [status].
  Future<void> pumpAction(WidgetTester tester, ActionStatus status) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActionList(
              actions: [
                PanelAction(
                  id: 'tests',
                  title: 'Run Tests',
                  description: 'Run',
                  details: const [_detail],
                  icon: Icons.science_rounded,
                  onRun: () {},
                  onStop: () {},
                  status: status,
                ),
              ],
            ),
          ),
        ),
      );

  // The row lays its button out twice, the narrow row's spare hidden: the
  // one shown alone is hit
  final ring = find.descendant(
    of: find.byType(TaskButton).hitTestable(),
    matching: find.byType(CircularProgressIndicator),
  );
  final stop = find.byIcon(Icons.stop_rounded).hitTestable();

  testWidgets('a running action rings its Stop, a live one stops ringing', (
    tester,
  ) async {
    await pumpAction(tester, ActionStatus.running);
    expect(ring, findsOneWidget);
    expect(stop, findsOneWidget);

    await pumpAction(tester, ActionStatus.live);
    expect(ring, findsNothing);
    expect(stop, findsOneWidget);
  });

  testWidgets('the chevron opens what the action does, as bullets', (
    tester,
  ) async {
    await pumpAction(tester, ActionStatus.idle);
    final detail = find.text('• $_detail');
    expect(detail, findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pump();
    expect(detail, findsOneWidget);
  });
}
