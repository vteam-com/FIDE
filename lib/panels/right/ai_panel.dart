// ignore_for_file: deprecated_member_use

import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/ai_view.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/ollama_step.dart';
import 'package:fide/panels/right/ai_panel.ai_tools_view.dart';
import 'package:fide/panels/right/ai_panel.ai_transcript_entry.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/widget_services/local_model_menu.dart';
import 'package:fide/widget_services/ollama_setup_action.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/dropdown_menu_button.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The AI assistant: the Ollama setup, the chat of [aiChatProvider],
/// which outlives this panel, and the prompt input; or, in its Tools view,
/// the tools FIDE offers the model ([AiToolsView]).
class AIPanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const AIPanel({super.key});

  @override
  ConsumerState<AIPanel> createState() => _AIPanelState();
}

class _AIPanelState extends ConsumerState<AIPanel> {
  final TextEditingController _promptController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  /// The prompt's focus: taking it gets the model ready, so the local
  /// model loads while the question is typed.
  final FocusNode _promptFocus = FocusNode();

  /// The view shown under the sub tabs.
  AiView _view = AiView.chat;

  @override
  void initState() {
    super.initState();
    _promptFocus.addListener(_warmUpOnFocus);

    // Back to the latest message of a chat kept while the panel was hidden
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  @override
  void dispose() {
    _promptController.dispose();
    _scrollController.dispose();
    _promptFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(aiChatProvider);
    // Each run of steps as one entry, a repeated step counted
    final messages = ChatMessage.compacted(chat.messages);
    final setup = ref.watch(ollamaStatusProvider);
    final isReady = setup.value == OllamaStep.ready;
    // Follows new messages and the reply as it streams in
    ref.listen(
      aiChatProvider.select((chat) => (chat.messages.length, chat.draft)),
      (_, _) =>
          WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd()),
    );
    return Column(
      children: [
        SubTabBar<AiView>(
          values: AiView.values,
          selected: _view,
          onSelected: (view) => setState(() => _view = view),
        ),
        if (_view == AiView.tools)
          Expanded(child: AiToolsView(ref.read(aiChatProvider.notifier).tools)),
        // Setup instructions if no messages and not all ready
        if (_view == AiView.chat && messages.isEmpty && !isReady)
          Padding(
            padding: AppPadding.panelContent,
            child: ActionCard(
              title: 'Setup',
              icon: Icons.info_outline,
              child: const OllamaSetupAction(),
            ),
          ),

        // Transcript: one selection spans every entry
        if (_view == AiView.chat)
          Expanded(
            child: messages.isEmpty && !chat.isBusy
                ? const EmptyState(
                    message: 'Start a conversation with the AI assistant',
                  )
                : SelectionArea(
                    child: ListView.separated(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(AppSpacing.large),
                      itemCount: messages.length + (chat.isBusy ? 1 : 0),
                      separatorBuilder: (_ /*context*/, _ /*index*/) =>
                          const SizedBox(height: AppSpacing.large),
                      itemBuilder: (_ /*context*/, index) =>
                          index < messages.length
                          ? AiTranscriptEntry(message: messages[index])
                          : _buildWorking(chat.draft),
                    ),
                  ),
          ),
        HeaderBar(
          isFooter: true,
          child: Column(
            spacing: AppSpacing.tiny,
            children: [
              _buildPrompt(chat.action.hint, chat.isBusy),
              _buildFooter(chat.action, hasSetup: setup.hasValue),
            ],
          ),
        ),
      ],
    );
  }

  /// The action new prompts use and, once the setup is known ([hasSetup]),
  /// the model answering them, as menus.
  Widget _buildFooter(AiAction selected, {required bool hasSetup}) {
    final notifier = ref.read(aiChatProvider.notifier);
    return Row(
      spacing: AppSpacing.medium,
      children: [
        // Apart from the model menu, so it can't be taken for deleting it
        CompactIconButton(
          icon: Icons.delete_outline,
          tooltip: 'Clear Chat',
          onPressed: notifier.clear,
        ),
        DropdownMenuButton<AiAction>(
          tooltip: 'Action',
          initialValue: selected,
          itemBuilder: (_) => [
            for (final action in AiAction.values)
              IconMenuItem(
                value: action,
                icon: action == selected ? Icons.check : null,
                label: action.label,
              ),
          ],
          onSelected: notifier.selectAction,
          label: Text(selected.label, style: AppTextStyle.caption),
        ),
        const Spacer(),
        if (hasSetup) const Flexible(child: LocalModelMenu()),
      ],
    );
  }

  /// The prompt box with its Send button, or Stop while a reply is
  /// pending.
  Widget _buildPrompt(String hint, bool isBusy) {
    final notifier = ref.read(aiChatProvider.notifier);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): _send,
        const SingleActivator(LogicalKeyboardKey.escape): notifier.cancel,
      },
      child: AppTextField(
        controller: _promptController,
        focusNode: _promptFocus,
        hintText: hint,
        maxLines: AppMetric.aiInputMaxLines,
        minLines: 1,
        trailing: TaskButton(
          icon: Icons.arrow_upward,
          tooltip: 'Send (Enter)',
          running: isBusy,
          onRun: _send,
          onStop: notifier.cancel,
        ),
      ),
    );
  }

  /// The last transcript entry while a reply or task is pending: the
  /// reply as it streams in, [draft], else a line saying how to stop; the
  /// ring around the prompt's Stop button shows the progress.
  Widget _buildWorking(String draft) {
    if (draft.isNotEmpty) {
      return AiTranscriptEntry(
        message: ChatMessage(content: draft, isUser: false),
      );
    }
    return SelectionContainer.disabled(
      child: Text(
        'Working… Esc to stop',
        style: AppTextStyle.secondary(context),
      ),
    );
  }

  /// Scrolls the chat to its latest message.
  void _scrollToEnd() {
    if (!mounted || !_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: AppDuration.messageAnimation,
      curve: Curves.easeOut,
    );
  }

  /// Gets the model ready once the prompt takes focus.
  void _warmUpOnFocus() {
    if (_promptFocus.hasFocus) ref.read(aiChatProvider.notifier).warmUp();
  }

  /// Sends the prompt, ignored while a reply is pending like the disabled
  /// Send button.
  void _send() {
    final chat = ref.read(aiChatProvider.notifier);
    if (ref.read(aiChatProvider).isBusy) return;
    final text = _promptController.text.trim();
    _promptController.clear();
    chat.send(text);
  }
}
