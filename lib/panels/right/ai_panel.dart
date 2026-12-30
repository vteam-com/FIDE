import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/ollama_step.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/panels/right/ai_panel.ai_tools_view.dart';
import 'package:fide/panels/right/ai_panel.ai_transcript_entry.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/ai_prompt_quote.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/widget_services/local_model_menu.dart';
import 'package:fide/widget_services/ollama_setup_action.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/dropdown_menu_button.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The AI assistant: the Ollama setup, the chat of [aiChatProvider],
/// which outlives this panel, and the prompt input; or, in its place, the
/// tools FIDE offers the model ([AiToolsView]), shown by the footer's Tools
/// toggle or while the prompt is a slash command, such as `/`.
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

  /// Starts a prompt showing the tools instead of asking the model.
  static const String _slash = '/';

  /// The spaces ending a slash command's one word.
  static final RegExp _space = RegExp(r'\s');

  /// Whether the Tools toggle is on.
  bool _isToolsOn = false;

  /// Whether the prompt is a slash command, such as `/` or `/tools`.
  bool _isSlashCommand = false;

  /// How far above the end the transcript may be scrolled and still
  /// follow new messages and the reply streaming in: a user who scrolled
  /// further up reads an earlier message, which is left in view.
  static const double _followSlack = AppSize.rowHeight;

  /// The messages [_compacted] was worked out from.
  List<ChatMessage>? _compactedFrom;

  /// The transcript's entries for [_compactedFrom], worked out once per
  /// list of messages rather than once per build.
  List<ChatMessage> _compacted = const [];

  @override
  void initState() {
    super.initState();
    _promptFocus.addListener(_warmUpOnFocus);
    _promptController.addListener(_followSlashCommand);

    // Back to the latest message of a chat kept while the panel was hidden
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
    // The editor's Ask AI quotes the code, whether the panel showed or not
    ref.listenManual(aiPromptQuoteProvider, (_, quote) {
      if (quote == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) => _takeQuote());
    }, fireImmediately: true);
  }

  /// Puts the quote the editor's Ask AI left at the end of the prompt and
  /// focuses it, for the user to ask about the code quoted.
  void _takeQuote() {
    if (!mounted) return;
    final quote = ref.read(aiPromptQuoteProvider.notifier).take();
    if (quote == null) return;
    final typed = _promptController.text.trimRight();
    final text = '${typed.isEmpty ? '' : '$typed '}$quote ';
    _promptController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _promptFocus.requestFocus();
  }

  @override
  void dispose() {
    _promptController.dispose();
    _scrollController.dispose();
    _promptFocus.dispose();
    super.dispose();
  }

  /// [messages] as the transcript shows them, each run of steps as one
  /// entry, a repeated step counted; worked out again only for new
  /// messages.
  List<ChatMessage> _compactedOf(List<ChatMessage> messages) {
    if (!identical(messages, _compactedFrom)) {
      _compactedFrom = messages;
      _compacted = ChatMessage.compacted(messages);
    }
    return _compacted;
  }

  @override
  Widget build(BuildContext context) {
    // Not the reply streaming in, which its own entry watches
    final messages = _compactedOf(
      ref.watch(aiChatProvider.select((chat) => chat.messages)),
    );
    final isBusy = ref.watch(aiChatProvider.select((chat) => chat.isBusy));
    final action = ref.watch(aiChatProvider.select((chat) => chat.action));
    final setup = ref.watch(ollamaStatusProvider);
    final isReady = setup.value == OllamaStep.ready;
    // Follows new messages, and the reply as it streams in, while the end
    // shows
    ref.listen(
      aiChatProvider.select((chat) => chat.messages.length),
      (_, _) => _followEnd(animate: true),
    );
    ref.listen(
      aiChatProvider.select((chat) => chat.draft),
      (_, _) => _followEnd(animate: false),
    );
    return Column(
      children: [
        if (_showsTools)
          Expanded(child: AiToolsView(ref.read(aiChatProvider.notifier).tools)),
        // Setup instructions if no messages and not all ready
        if (!_showsTools && messages.isEmpty && !isReady)
          Padding(
            padding: AppPadding.panelContent,
            child: ActionCard(
              title: AppStrings.setup,
              icon: Icons.info_outline,
              child: const OllamaSetupAction(),
            ),
          ),

        // Transcript: one selection spans every entry
        if (!_showsTools)
          Expanded(
            child: messages.isEmpty && !isBusy
                ? const EmptyState(
                    icon: AppIcon.ai,
                    message: AiStrings.startConversation,
                  )
                : SelectionArea(
                    child: PanelScrollView.builder(
                      controller: _scrollController,
                      sections: [
                        for (final message in messages)
                          [(_) => AiTranscriptEntry(message: message)],
                        if (isBusy) [(_) => const _WorkingEntry()],
                      ],
                    ),
                  ),
          ),
        HeaderBar(
          isFooter: true,
          child: Column(
            spacing: AppSpacing.tiny,
            children: [
              _buildPrompt(action.hint, isBusy),
              _buildFooter(action, hasSetup: setup.hasValue),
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
          icon: AppIcon.clear,
          tooltip: AiStrings.clearChat,
          onPressed: notifier.clear,
        ),
        DropdownMenuButton<AiAction>.choice(
          tooltip: AiStrings.aiAction,
          values: AiAction.values,
          selected: selected,
          labelOf: (action) => action.label,
          onSelected: notifier.selectAction,
        ),
        CompactToggleButton(
          icon: Icons.build_outlined,
          tooltip: ShortcutHelpEntry.tooltip(
            AiStrings.tools,
            AppShortcut.aiTools,
          ),
          isOn: _showsTools,
          onChanged: _showTools,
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
        AppShortcut.submit: _send,
        AppShortcut.dismiss: notifier.cancel,
      },
      child: AppTextField(
        controller: _promptController,
        focusNode: _promptFocus,
        hintText: hint,
        maxLines: AppMetric.aiInputMaxLines,
        minLines: 1,
        trailing: TaskButton(
          icon: AppIcon.send,
          tooltip: ShortcutHelpEntry.tooltip(
            AiStrings.send,
            AppShortcut.submit,
          ),
          running: isBusy,
          onRun: _send,
          onStop: notifier.cancel,
        ),
      ),
    );
  }

  /// Whether the transcript shows its end, within [_followSlack]; true
  /// before it lays out.
  bool get _showsEnd =>
      !_scrollController.hasClients ||
      _scrollController.position.extentAfter <= _followSlack;

  /// Keeps the end of the transcript in view as it grows, once laid out,
  /// when it showed before: sliding there for a new message when
  /// [animate], else jumping, so a reply streaming in starts no animation
  /// per piece; a user who scrolled up stays where they are.
  void _followEnd({required bool animate}) {
    if (!_showsEnd) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToEnd(animate: animate),
    );
  }

  /// Scrolls the chat to its latest message, sliding there when
  /// [animate].
  void _scrollToEnd({bool animate = true}) {
    if (!mounted || !_scrollController.hasClients) return;
    final end = _scrollController.position.maxScrollExtent;
    if (!animate) return _scrollController.jumpTo(end);
    unawaited(
      _scrollController.animateTo(
        end,
        duration: AppDuration.messageAnimation,
        curve: Curves.easeOut,
      ),
    );
  }

  /// Whether the tools show in place of the chat.
  bool get _showsTools => _isToolsOn || _isSlashCommand;

  /// Shows the tools, or the chat again when not [show], clearing a slash
  /// command that showed them.
  void _showTools(bool show) {
    if (!show && _isSlashCommand) _promptController.clear();
    setState(() => _isToolsOn = show);
  }

  /// Shows the tools while the prompt is a slash command: one word
  /// starting with [_slash].
  void _followSlashCommand() {
    final text = _promptController.text.trim();
    final isSlashCommand = text.startsWith(_slash) && !text.contains(_space);
    if (isSlashCommand != _isSlashCommand) {
      setState(() => _isSlashCommand = isSlashCommand);
    }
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
    // A slash command keeps the tools shown, never asking the model
    final isSlashCommand = _isSlashCommand;
    _promptController.clear();
    if (isSlashCommand) {
      setState(() => _isToolsOn = true);
      return;
    }
    chat.send(text);
    // The prompt sent shows, wherever the transcript was scrolled
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }
}

/// The last transcript entry while a reply or task is pending: the reply
/// as it streams in, else a line saying how to stop; the ring around the
/// prompt's Stop button shows the progress. It alone watches the reply,
/// so each piece streaming in rebuilds no other entry.
class _WorkingEntry extends ConsumerWidget {
  /// Creates the entry.
  const _WorkingEntry();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(aiChatProvider.select((chat) => chat.draft));
    if (draft.isNotEmpty) {
      return AiTranscriptEntry(
        message: ChatMessage(content: draft, isUser: false),
        linksCode: false,
      );
    }
    return SelectionContainer.disabled(
      child: Text(AiStrings.aiWorking, style: AppTextStyle.secondary(context)),
    );
  }
}
