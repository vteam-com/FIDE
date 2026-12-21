import 'dart:async';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/panels/right/ai_panel.ai_transcript_entry.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:fide/models/ollama_model.dart';
import 'package:fide/models/ollama_step.dart';
import 'package:fide/panels/right/ai_panel.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/ai_prompt_quote.dart';
import 'package:fide/providers/ollama_model_provider.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/chat_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_chat_model.dart';

/// An Ollama setup found ready, without checking the machine, recording
/// the models picked instead of downloading them.
class _Ready extends OllamaStatusNotifier {
  /// Tags of the models picked, in order.
  static final List<String> picked = [];

  @override
  Future<OllamaStep> build() async => OllamaStep.ready;

  @override
  Future<String?> use(String tag) async {
    picked.add(tag);
    return null;
  }
}

/// Tag of the model the panel answers with.
final String _mimo = LocalModel.defaultModel.tag;

/// Tag of a model downloaded that FIDE doesn't recommend.
const String _llama = 'llama3:8b';

/// The Tools view's line naming read_file, which other tools' descriptions
/// mention too.
final RegExp _readFileTool = RegExp(r'read_file$');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Pumps the AI panel asking [model], with the local model ready.
  Future<ProviderContainer> pump(WidgetTester tester, ChatModel model) async {
    final container = ProviderContainer(
      overrides: [
        chatModelProvider.overrideWithValue(model),
        ollamaStatusProvider.overrideWith(_Ready.new),
        ollamaModelProvider.overrideWithValue(
          OllamaModel(
            name: _mimo,
            isFallback: false,
            preferred: _mimo,
            downloaded: {_mimo, _llama},
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: AIPanel())),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('names the local model once it is ready', (tester) async {
    await pump(tester, FakeChatModel());

    expect(find.text(LocalModel.mimo.label), findsOneWidget);
    expect(find.text('Setup'), findsNothing);
  });

  testWidgets('lists the tools FIDE offers the model from its Tools toggle', (
    tester,
  ) async {
    await pump(tester, FakeChatModel());
    await tester.tap(find.byIcon(Icons.build_outlined));
    await tester.pumpAndSettle();

    expect(find.textContaining(_readFileTool), findsOneWidget);
    // Each tool by its name, which another's description may name
    for (final tool in ['rename_file', 'rename_symbol']) {
      expect(find.textContaining(RegExp('^.+ $tool\$')), findsOneWidget);
    }
    expect(find.textContaining('run_quick_fix'), findsOneWidget);
    expect(
      find.text('Start a conversation with the AI assistant'),
      findsNothing,
    );
  });

  testWidgets('takes the editor\'s quote of the code into the prompt', (
    tester,
  ) async {
    final container = await pump(tester, FakeChatModel());
    await tester.enterText(find.byType(TextField), 'explain');

    container.read(aiPromptQuoteProvider.notifier).quote('lib/a.dart:3-9');
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'explain lib/a.dart:3-9 ');
    expect(field.focusNode!.hasFocus, isTrue);
    expect(container.read(aiPromptQuoteProvider), isNull);
  });

  testWidgets('a slash command shows the tools without asking the model', (
    tester,
  ) async {
    final model = FakeChatModel();
    await pump(tester, model);
    await tester.enterText(find.byType(TextField), '/');
    await tester.pumpAndSettle();

    expect(find.textContaining(_readFileTool), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.textContaining(_readFileTool), findsOneWidget);
    expect(model.prompts, isEmpty);
    expect(model.chats, isEmpty);
  });

  testWidgets('downloads the model named, as pasted from ollama.com', (
    tester,
  ) async {
    _Ready.picked.clear();
    await pump(tester, FakeChatModel());

    await tester.tap(find.text(LocalModel.mimo.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download Model…'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'ollama pull flint-1.1',
    );
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();

    expect(_Ready.picked, ['flint-1.1']);
  });

  testWidgets('lists the model in use, the others downloaded, then those '
      'recommended', (tester) async {
    _Ready.picked.clear();
    await pump(tester, FakeChatModel());

    await tester.tap(find.text(LocalModel.mimo.label));
    await tester.pumpAndSettle();

    // The one in use checked on top, then the other one downloaded
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text(_llama), findsOneWidget);
    // Then those recommended not downloaded, with the memory they need
    for (final model in LocalModel.values) {
      expect(find.text('${model.minMemoryGb} GB+ RAM'), findsWidgets);
    }
    // The two recommended, then Download Model…
    expect(find.byIcon(AppIcon.download), findsNWidgets(3));
    expect(find.text('Search Models…'), findsOneWidget);
    final top = tester.getTopLeft(find.byIcon(Icons.check)).dy;
    final other = tester.getTopLeft(find.text(_llama)).dy;
    final recommended = tester
        .getTopLeft(find.text(LocalModel.qwen38.label))
        .dy;
    expect(top < other && other < recommended, isTrue);

    await tester.tap(find.text(_llama));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocalModel.mimo.label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocalModel.qwen38.label));
    await tester.pumpAndSettle();
    expect(_Ready.picked, [_llama, LocalModel.qwen38.tag]);
  });

  testWidgets('shows the reply as it streams in', (tester) async {
    final release = Completer<void>();
    final container = await pump(
      tester,
      StreamingChatModel(
        start: 'A widget',
        answer: 'A widget that never changes.',
        release: release.future,
      ),
    );

    unawaited(
      container
          .read(aiChatProvider.notifier)
          .send('What is it?', action: AiAction.ask),
    );
    await tester.pump(AppDuration.outputLogPublish);
    await tester.pump();
    expect(find.text('A widget'), findsOneWidget);

    release.complete();
    await tester.pumpAndSettle();
    expect(find.text('A widget that never changes.'), findsOneWidget);
    expect(find.text('Working… Esc to stop'), findsNothing);
  });

  testWidgets('focusing the prompt gets the model ready', (tester) async {
    final model = FakeChatModel();
    await pump(tester, model);

    await tester.tap(find.byType(TextField));
    await tester.pump();

    expect(model.warmUps, 1);
  });

  testWidgets('a one-line step is as tall as its hover toolbar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiTranscriptEntry(
            message: ChatMessage(
              content: '🔧 check_build',
              isUser: false,
              isProgress: true,
              timestamp: DateTime.now(),
            ),
          ),
        ),
      ),
    );
    final entry = find.byType(AiTranscriptEntry);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: tester.getCenter(entry));
    await tester.pump();

    final toolbar = find.byType(CopyButton);
    expect(toolbar, findsOneWidget);
    // The toolbar lies within the entry, so nothing clips it
    expect(
      tester
          .getRect(entry)
          .contains(tester.getBottomRight(toolbar) - const Offset(1, 1)),
      isTrue,
    );
  });
}
