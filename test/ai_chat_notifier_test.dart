import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/ai_panel_busy_provider.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/chat_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_chat_model.dart';
import 'notifier_container.dart';
import 'open_project_helper.dart';
import 'test_files.dart';

void main() {
  late ProviderContainer container;
  late FakeChatModel model;

  setUp(() {
    model = FakeChatModel(answer: (_) => 'It prints a greeting.');
    container = testContainer(
      overrides: [chatModelProvider.overrideWithValue(model)],
    );
  });

  test('clears the conversation, so the next prompt starts fresh', () async {
    final chat = container.read(aiChatProvider.notifier);
    await chat.send('What does this do?', action: AiAction.ask);

    chat.clear();

    final state = container.read(aiChatProvider);
    expect(state.messages, isEmpty);
    expect(state.isBusy, isFalse);
    expect(state.action, AiAction.ask);
  });

  test('keeps the conversation outside the panel', () async {
    await container
        .read(aiChatProvider.notifier)
        .send('What does this do?', action: AiAction.ask);

    final chat = container.read(aiChatProvider);
    expect(
      [for (final message in chat.messages) message.content],
      ['What does this do?', 'It prints a greeting.'],
    );
    expect(chat.isBusy, isFalse);
    expect(chat.action, AiAction.ask);
    expect(model.prompts.single, contains('Request: What does this do?'));
  });

  test('a review without a project asks to open one', () async {
    await container
        .read(aiChatProvider.notifier)
        .send('', action: AiAction.dryReview);

    expect(
      container.read(aiChatProvider).messages.last.content,
      'Open a project to review it.',
    );
    expect(model.prompts, isEmpty);
  });

  test('a request to improve the coverage goes to code, which needs a '
      'coverage report, not to the agent', () async {
    openProjectAt(container, tempDir('fide_chat_coverage_').path);

    await container
        .read(aiChatProvider.notifier)
        .send('add a test to improve code coverage', action: AiAction.ask);

    expect(
      container.read(aiChatProvider).messages.last.content,
      TestStrings.measureCoverageFirst,
    );
    expect(model.chats, isEmpty);
  });

  test('the AI panel is busy during a task or an Ollama setup step', () {
    bool busy() => container.read(aiPanelBusyProvider);
    final chat = container.read(aiChatProvider.notifier);
    final setup = container.read(ollamaSetupRunningProvider.notifier);
    expect(busy(), isFalse);

    final task = chat.beginTask('Translate with AI')!;
    expect(busy(), isTrue);
    chat.endTask(task, 'Translated');
    expect(busy(), isFalse);

    setup.set(true);
    expect(busy(), isTrue);
    setup.set(false);
    expect(busy(), isFalse);
  });

  test('shows a task with its progress until it ends', () {
    final chat = container.read(aiChatProvider.notifier);

    final task = chat.beginTask('Translate with AI')!;
    chat.addReply('Translating 1–20 of 22 keys into French…', isProgress: true);
    expect(chat.isBusy, isTrue);
    chat.endTask(task, 'Translated 22 strings in 1 files');

    final state = container.read(aiChatProvider);
    expect(state.isBusy, isFalse);
    expect(state.messages.first.isUser, isTrue);
    expect(state.messages.last.content, 'Translated 22 strings in 1 files');
  });

  test('stops a pending task and its model requests', () {
    final task = AiCancelToken();
    final chat = container.read(aiChatProvider.notifier)
      ..beginTask('Translate with AI', cancel: task);

    chat.cancel();

    final state = container.read(aiChatProvider);
    expect(state.isBusy, isFalse);
    expect(state.messages.last.content, AppStrings.stopped);
    expect(task.isCancelled, isTrue);
  });

  test('a second task waits for the first, which a stale end leaves', () {
    final chat = container.read(aiChatProvider.notifier);

    final first = chat.beginTask('Translate with AI')!;
    expect(chat.beginTask('Explain'), isNull);
    chat.cancel();
    final second = chat.beginTask('Explain')!;
    // The stopped task ends late: the one holding the chat goes on
    chat.endTask(first, 'Translated');

    expect(chat.isBusy, isTrue);
    expect(
      container.read(aiChatProvider).messages.map((m) => m.content),
      isNot(contains('Translated')),
    );
    chat.endTask(second, 'Explained');
    expect(chat.isBusy, isFalse);
  });

  test('switching projects stops the pending task and empties the chat', () {
    final task = AiCancelToken();
    final chat = container.read(aiChatProvider.notifier)
      ..selectAction(AiAction.dryReview);
    final id = chat.beginTask('Translate with AI', cancel: task)!;
    container.read(commandRunnerProvider.notifier).reportBuildErrors('x');

    openProjectAt(container, '/other');
    chat.endTask(id, 'Translated');

    final state = container.read(aiChatProvider);
    expect(task.isCancelled, isTrue);
    expect(state.messages, isEmpty);
    expect(state.isBusy, isFalse);
    expect(state.action, AiAction.dryReview);
    expect(container.read(lastBuildErrorsProvider), isEmpty);
  });

  test('Fix Build on a cause code fixes answers by code, no model', () async {
    const root = '/projects/cards';
    openProjectAt(container, root);
    container
        .read(commandRunnerProvider.notifier)
        .reportBuildErrors(
          '$root/macos/Runner.xcodeproj: error: No Accounts: Add a new '
          'account in Accounts settings.',
        );

    await container
        .read(aiChatProvider.notifier)
        .send('', action: AiAction.fixBuild);

    expect(model.prompts, isEmpty);
    expect(
      container.read(aiChatProvider).messages.last.content,
      AiStrings.aiBuildFixedByCode(
        RunStrings.xcodeAccountMissingReason,
        RunStrings.openInXcode,
      ),
    );
  });

  test('shows the reply as it streams in, until it lands', () async {
    final release = Completer<void>();
    final streaming = StreamingChatModel(
      start: 'It prints',
      answer: 'It prints a greeting.',
      release: release.future,
    );
    final streamed = testContainer(
      overrides: [chatModelProvider.overrideWithValue(streaming)],
    );

    final reply = streamed
        .read(aiChatProvider.notifier)
        .send('Explain', action: AiAction.ask);
    await Future<void>.delayed(AppDuration.outputLogPublish * 2);
    expect(streamed.read(aiChatProvider).draft, 'It prints');

    release.complete();
    await reply;
    final chat = streamed.read(aiChatProvider);
    expect(chat.draft, isEmpty);
    expect(chat.messages.last.content, 'It prints a greeting.');
  });

  test('Ask AI answers a question without editing the project', () async {
    final project = tempDir('fide_ask_');
    final agentModel = FakeChatModel(chatReplies: [answer('4')]);
    final asked = testContainer(
      overrides: [chatModelProvider.overrideWithValue(agentModel)],
    );
    openProjectAt(asked, project.path);

    await asked
        .read(aiChatProvider.notifier)
        .send('2+2=', action: AiAction.ask);

    expect(asked.read(aiChatProvider).messages.last.content, '4');
    expect(agentModel.toolNames.single, isNot(contains('write_file')));
    expect(agentModel.toolNames.single, isNot(contains('run_quick_fix')));
    // The open file isn't named to a question not about it
    expect(agentModel.chats.single.last['content'], '2+2=');
  });

  test('warms the model up', () async {
    await container.read(aiChatProvider.notifier).warmUp();

    expect(model.warmUps, 1);
  });
}
