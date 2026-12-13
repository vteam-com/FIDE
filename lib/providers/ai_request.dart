import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [AiRequests] that hand work to the AI panel.
final aiRequestsProvider = Provider<AiRequests>(
  (ref) => AiRequests(
    chat: ref.watch(aiChatProvider.notifier),
    showPanel: () => showRightPanelTab(ref.read, RightPanelTab.ai),
  ),
);

/// Hands work to the AI panel from anywhere, including code that outlives
/// the widget that started it.
class AiRequests {
  /// Creates the requests sending prompts to [chat] after [showPanel]
  /// shows the AI panel.
  const AiRequests({required this.chat, required this.showPanel});

  /// The AI panel's conversation.
  final AiChatNotifier chat;

  /// Shows the right panel on its AI tab, where the chat and its tasks are.
  final VoidCallback showPanel;

  /// Shows the AI panel and has it send [request] as an Ask AI prompt, so
  /// the agent edits the project files to do it.
  void ask(String request) => _send(request, AiAction.ask);

  /// Shows the AI panel and has it run Fix Build on the errors of the last
  /// failed build (`lastBuildErrorsProvider`), so the agent edits the
  /// project files until it builds.
  void fixBuild() => _send('', AiAction.fixBuild);

  /// Shows the AI panel and has it send [errors], which came from
  /// [source] (a test run, the app running), as an Ask AI request to fix
  /// their cause, so the agent edits the project files.
  void fixErrors(String errors, String source) => ask(
    '${AppStrings.aiFixErrorsRequest(source)}\n\n```\n'
    '${errors.trim().truncated(AppMetric.aiBuildErrorChars)}\n```',
  );

  /// Shows the AI panel and has it send [text] for [action].
  void _send(String text, AiAction action) {
    showPanel();
    chat.send(text, action: action);
  }
}
