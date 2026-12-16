import 'dart:async';

import 'package:fide/models/action_outcome.dart';
import 'package:fide/providers/saves_hold.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a task run to its outcome hands it on, then shows it in the '
      'dialog, in place of its progress, until Close', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (built) {
              context = built;
              return const Scaffold(body: Text('The app'));
            },
          ),
        ),
      ),
    );
    final done = Completer<ActionOutcome?>();
    late BlockingTask task;
    var closed = false;
    ActionOutcome? handed;

    unawaited(
      BlockingTaskDialog.runToOutcome(
        context,
        title: 'Wire App',
        step: 'Wiring the app…',
        run: (running) {
          task = running;
          return done.future;
        },
        onOutcome: (outcome) => handed = outcome,
      ).then((_) => closed = true),
    );
    await tester.pump();
    task.report('Writing main.dart…');
    await tester.pump();
    expect(find.text('Writing main.dart…'), findsOneWidget);
    // Its saves wait to rerun the analyses until its outcome shows
    final container = ProviderScope.containerOf(context, listen: false);
    expect(container.read(savesHeld), isTrue);

    done.complete(const ActionOutcome.success('main.dart updated'));
    await tester.pump();
    await tester.pump();
    expect(find.text('main.dart updated'), findsOneWidget);
    expect(container.read(savesHeld), isFalse);
    expect(handed?.message, 'main.dart updated');
    expect(find.text('Writing main.dart…'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    expect(closed, isFalse);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(find.byType(BlockingTaskDialog), findsNothing);
  });

  testWidgets('blocks the app while its task runs, showing its steps, '
      'Cancel asking it to stop, until it ends', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (built) {
              context = built;
              return const Scaffold(body: Text('The app'));
            },
          ),
        ),
      ),
    );
    final done = Completer<String>();
    late BlockingTask task;

    final result = BlockingTaskDialog.run(
      context,
      title: 'Fix States',
      step: 'Analyzing the project…',
      run: (running) {
        task = running;
        return done.future;
      },
    );
    await tester.pump();
    expect(find.text('Fix States'), findsOneWidget);
    expect(find.text('Analyzing the project…'), findsOneWidget);

    task.report('Fixing a.dart (1 of 2)…');
    await tester.pump();
    expect(find.text('Fixing a.dart (1 of 2)…'), findsOneWidget);

    // Neither Escape nor a click on the scrim closes it
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.tapAt(Offset.zero);
    await tester.pump();
    expect(find.byType(BlockingTaskDialog), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(task.isCancelled, isTrue);
    expect(find.text(BlockingTaskDialog.cancellingStep), findsOneWidget);

    done.complete('stopped');
    expect(await result, 'stopped');
    await tester.pumpAndSettle();
    expect(find.byType(BlockingTaskDialog), findsNothing);
  });

  testWidgets('asks its confirmation in place, its question above the '
      'explanation, then shows the steps in the same dialog', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (built) {
              context = built;
              return const Scaffold(body: Text('The app'));
            },
          ),
        ),
      ),
    );
    final confirmed = Completer<bool>();
    final done = Completer<void>();
    late BlockingTask task;

    final result = BlockingTaskDialog.run(
      context,
      title: 'Fix States',
      step: 'Analyzing the project…',
      run: (running) async {
        task = running;
        confirmed.complete(
          await running.confirm(
            'Fix 2 files? Moves each State beside its widget.',
            confirmLabel: 'Fix States',
          ),
        );
        running.report('Fixing a.dart (1 of 2)…');
        await done.future;
      },
    );
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Fix 2 files?'), findsOneWidget);
    expect(find.text('Moves each State beside its widget.'), findsOneWidget);

    await tester.tap(find.widgetWithText(PrimaryButton, 'Fix States'));
    await tester.pump();
    expect(await confirmed.future, isTrue);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Fix 2 files?'), findsNothing);
    expect(find.text('Fixing a.dart (1 of 2)…'), findsOneWidget);
    expect(task.isCancelled, isFalse);

    done.complete();
    await result;
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('closes when its task fails, passing the failure on', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (built) {
              context = built;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    final result = BlockingTaskDialog.run<void>(
      context,
      title: 'Split',
      step: 'Planning…',
      run: (_) async => throw StateError('broken'),
    );

    await expectLater(result, throwsStateError);
    await tester.pumpAndSettle();
    expect(find.byType(BlockingTaskDialog), findsNothing);
  });
}
