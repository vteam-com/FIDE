import 'dart:async';

import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/dialogs/quick_fix_prompts.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  testWidgets('a blocked fix shows its outcome in its dialog, with Close, '
      'never as a message bar', (tester) async {
    final (context, _) = await pumpContext(tester);
    final reporter = QuickFixReporter(context);
    var closed = false;

    unawaited(
      reporter
          .block('Upgrade Packages', (_) async {
            // As the controller does: reported while the dialog is up
            const QuickFixOutcome outcome = (
              summary: 'Upgraded 2 packages',
              changedFiles: ['pubspec.yaml'],
            );
            await reporter.notify(outcome.summary, StatusTone.success);
            return outcome;
          })
          .then((_) => closed = true),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BlockingTaskDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BlockingTaskDialog),
        matching: find.text('Upgraded 2 packages'),
      ),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(closed, isFalse);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(find.byType(BlockingTaskDialog), findsNothing);
  });

  testWidgets('a message while no dialog is up shows as a bar', (tester) async {
    final (context, _) = await pumpContext(tester);
    final reporter = QuickFixReporter(context);

    await reporter.notify('The AI is busy', StatusTone.error);
    await tester.pump();

    expect(find.byType(BlockingTaskDialog), findsNothing);
    expect(find.text('The AI is busy'), findsOneWidget);
  });
}
