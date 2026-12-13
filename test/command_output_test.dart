import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/widget_services/command_action_list.dart';
import 'package:fide/widget_services/command_output.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:fide/widgets/action_list.dart';
import 'package:fide/widgets/ai_button.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_chat_model.dart';

const String _id = 'run';
const String _log = 'log';
const String _source = 'a test run';

void main() {
  /// Shows a [CommandActionList] with one action and the [CommandOutput]
  /// of its log, then starts a run of that action, reporting its errors
  /// for Fix Build when [reportsBuildErrors], whose output the returned
  /// sink receives; completing the returned exit ends the run. The
  /// returned container answers AI requests with [model].
  Future<(ProviderContainer, BuildOutput, Completer<int>)> start(
    WidgetTester tester, {
    bool reportsBuildErrors = false,
    FakeChatModel? model,
  }) async {
    final container = ProviderContainer(
      overrides: [
        chatModelProvider.overrideWithValue(model ?? FakeChatModel()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  CommandActionList(
                    logKey: _log,
                    actions: [
                      PanelAction(
                        id: _id,
                        title: 'Run',
                        description: 'Runs the app',
                        details: const ['Runs the app'],
                        icon: Icons.play_arrow,
                        onRun: () {},
                      ),
                    ],
                  ),
                  const CommandOutput(logKey: _log, errorSource: _source),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final exit = Completer<int>();
    late BuildOutput output;
    unawaited(
      container
          .read(commandRunnerProvider.notifier)
          .run(
            _id,
            logKey: _log,
            startMessages: const ['start'],
            command: (o) {
              output = o;
              return exit.future;
            },
            successMessage: 'ok',
            failureMessage: (code) => 'failed $code',
            errorPrefix: 'error: ',
            reportsBuildErrors: reportsBuildErrors,
          ),
    );
    await tester.pump();
    return (container, output, exit);
  }

  /// Ends the run [exit] completes with [exitCode] and waits out its
  /// status reset.
  Future<void> finish(
    WidgetTester tester,
    Completer<int> exit, {
    int exitCode = 0,
  }) async {
    exit.complete(exitCode);
    await tester.pump();
    await tester.pump(AppDuration.buildStatusResetDelay);
  }

  testWidgets('log lines show without rebuilding the action buttons', (
    tester,
  ) async {
    final (_, output, exit) = await start(tester);
    ActionList actionList() => tester.widget(find.byType(ActionList));
    final before = actionList();

    output.onOutput('compiling');
    await tester.pump(AppDuration.outputLogPublish);

    expect(find.textContaining('compiling', findRichText: true), findsOne);
    expect(identical(actionList(), before), isTrue);

    await finish(tester, exit);
    expect(identical(actionList(), before), isFalse);
  });

  /// The Errors section's Fix Build button.
  final fixBuild = find.widgetWithText(AiButton, AiAction.fixBuild.label);

  testWidgets('the errors of a failed build offer to fix it with AI', (
    tester,
  ) async {
    const error = 'lib/main.dart:3:5: Error: Expected ";"';
    final model = FakeChatModel(answer: (_) => 'Added the semicolon.');
    final (container, output, exit) = await start(
      tester,
      reportsBuildErrors: true,
      model: model,
    );
    output.onError(error);
    await finish(tester, exit, exitCode: 1);

    await tester.tap(fixBuild.hitTestable());
    await tester.pump();

    final chat = container.read(aiChatProvider);
    expect(chat.action, AiAction.fixBuild);
    expect(chat.messages.first.content, AiAction.fixBuild.label);
    expect(model.prompts.single, contains(error));
  });

  testWidgets('shows output and errors in one console, in order', (
    tester,
  ) async {
    final (_, output, exit) = await start(tester);
    output
      ..onOutput('compiling')
      ..onError('lib/a.dart:1:2: Error: x')
      ..onOutput('still going');
    await finish(tester, exit);

    expect(find.byType(OutputPanel), findsOne);
    expect(
      find.textContaining(
        'compiling\nlib/a.dart:1:2: Error: x\nstill going',
        findRichText: true,
      ),
      findsOne,
    );
  });

  testWidgets('a failed run opens on its errors, the next on every line', (
    tester,
  ) async {
    final (container, output, exit) = await start(tester);
    output
      ..onOutput('compiling')
      ..onError('lib/a.dart:1:2: Error: x');
    await finish(tester, exit, exitCode: 1);

    final step = find.textContaining('compiling', findRichText: true);
    expect(step, findsNothing);
    expect(find.textContaining('Error: x', findRichText: true), findsOne);

    // The next run clears the log and starts on every line
    final next = Completer<int>();
    unawaited(
      container
          .read(commandRunnerProvider.notifier)
          .run(
            _id,
            logKey: _log,
            startMessages: const ['again'],
            command: (_) => next.future,
            successMessage: 'ok',
            failureMessage: (code) => 'failed $code',
            errorPrefix: 'error: ',
          ),
    );
    await tester.pump();
    expect(find.textContaining('again', findRichText: true), findsOne);
    await finish(tester, next);
  });

  testWidgets('errors of a run that is no build offer to fix them', (
    tester,
  ) async {
    final model = FakeChatModel(answer: (_) => 'Fixed the total.');
    final (container, output, exit) = await start(tester, model: model);
    output
      ..onOutput('00:01 +0: loading test/cart_test.dart')
      // flutter test prints a failure on stdout, with its stack trace
      ..onOutput('══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══')
      ..onOutput('Expected: <3>')
      ..onOutput('  Actual: <2>')
      ..onOutput('#0      main.<anonymous closure> (test/cart_test.dart:9:5)')
      ..onOutput('════════════════════════════════════════════════════');
    await finish(tester, exit, exitCode: 1);

    expect(fixBuild, findsNothing);
    await tester.tap(
      find.widgetWithText(AiButton, AppStrings.fixErrors).hitTestable(),
    );
    await tester.pump();

    final request = container.read(aiChatProvider).messages.first.content;
    expect(request, startsWith(AppStrings.aiFixErrorsRequest(_source)));
    expect(request, contains('Actual: <2>'));
    expect(request, contains('test/cart_test.dart:9:5'));
    expect(request, isNot(contains('loading')));
  });

  testWidgets('a run without errors offers no AI fix', (tester) async {
    final (_, output, exit) = await start(tester);
    output.onOutput('All tests passed!');
    await finish(tester, exit);

    expect(find.byType(AiButton), findsNothing);
  });

  testWidgets('a build that succeeds again takes the AI fix away', (
    tester,
  ) async {
    final (container, output, exit) = await start(
      tester,
      reportsBuildErrors: true,
    );
    output.onError('Error: Expected ";"');
    await finish(tester, exit, exitCode: 1);
    expect(fixBuild, findsWidgets);

    container.read(commandRunnerProvider.notifier).reportBuildErrors('');
    await tester.pump();

    expect(fixBuild, findsNothing);
  });
}
