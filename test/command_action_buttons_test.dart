import 'package:fide/widget_services/command_action_buttons.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An action named [title], run with [onRun].
PanelAction _action(String title, VoidCallback? onRun) => PanelAction(
  id: title,
  title: title,
  description: '$title the app',
  details: const ['One line'],
  icon: Icons.build_rounded,
  onRun: onRun,
);

void main() {
  testWidgets('each action is a labeled button, those that cannot run '
      'disabled, telling what they do', (tester) async {
    final ran = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: CommandActionButtons(
              logKey: 'log',
              actions: [
                _action('Clean', () => ran.add('Clean')),
                _action('Build', null),
              ],
            ),
          ),
        ),
      ),
    );

    TaskButton button(String id) => tester.widget(find.byKey(ValueKey(id)));
    expect(find.text('Clean'), findsOneWidget);
    expect(find.text('Build'), findsOneWidget);
    expect(button('Build').onRun, isNull);
    expect(button('Clean').tooltip, 'Clean the app\n• One line');

    await tester.tap(find.text('Clean'));
    expect(ran, ['Clean']);
  });
}
