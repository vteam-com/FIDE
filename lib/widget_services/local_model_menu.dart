import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/models/ollama_step.dart';
import 'package:fide/providers/local_model_notifier.dart';
import 'package:fide/providers/ollama_model_provider.dart';
import 'package:fide/providers/ollama_status_notifier.dart';
import 'package:fide/widget_services/ollama_setup_action.dart';
import 'package:fide/widgets/dropdown_menu_button.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/open_url.dart';
import 'package:fide/widgets/truncated_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The local model the AI answers with, as a menu: the one in use
/// checked on top, then the others Ollama has downloaded, then those FIDE
/// recommends ([LocalModel]) not yet downloaded, each with the memory it
/// needs, picking one downloading it; last, Search Models opens Ollama's
/// list of the models that call tools, and Download Model downloads and
/// picks the one named, as `ollama pull` does.
class LocalModelMenu extends ConsumerWidget {
  /// Creates the menu.
  const LocalModelMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(localModelProvider);
    final model = ref.watch(ollamaModelProvider);
    final isReady = ref.watch(ollamaStatusProvider).value == OllamaStep.ready;
    final isSettingUp = ref.watch(ollamaSetupRunningProvider);
    // The model requests go to once known, else the one picked
    final active = isReady ? model.name : picked;
    final others = [
      for (final tag in model.downloaded)
        if (tag != active) tag,
    ]..sort();
    final toDownload = [
      for (final recommended in LocalModel.values)
        if (recommended.tag != active &&
            !model.downloaded.contains(recommended.tag))
          recommended.tag,
    ];
    PopupMenuEntry<VoidCallback> entry(String tag, IconData? icon) =>
        _entry(context, ref, tag, icon, enabled: !isSettingUp);
    return DropdownMenuButton<VoidCallback>(
      tooltip: AiStrings.model,
      itemBuilder: (_) => [
        entry(active, DropdownMenuButton.markOf(isPicked: true)),
        for (final tag in others) entry(tag, null),
        if (toDownload.isNotEmpty) ...[
          const PopupMenuDivider(),
          for (final tag in toDownload) entry(tag, AppIcon.download),
        ],
        const PopupMenuDivider(),
        IconMenuItem(
          value: () => openUrl(context, LocalModel.searchUrl),
          icon: AppIcon.openOnSite,
          label: AiStrings.searchModels,
        ),
        IconMenuItem(
          value: () => _download(context, ref),
          enabled: !isSettingUp,
          icon: AppIcon.download,
          label: '${AiStrings.downloadModel}…',
        ),
      ],
      onSelected: (action) => action(),
      label: TruncatedText(
        isSettingUp
            ? AiStrings.settingUpModel(LocalModel.labelOf(picked))
            : isReady
            ? model.label
            : LocalModel.labelOf(picked),
        style: DropdownMenuButton.labelStyle,
      ),
    );
  }

  /// Asks for a model's name, as ollama.com shows it, then picks it.
  static Future<void> _download(BuildContext context, WidgetRef ref) async {
    final input = await MessageBox.promptForText(
      context,
      title: AiStrings.downloadModel,
      labelText: AiStrings.modelName,
      hintText: AiStrings.asOllamaComShowsIt,
      confirmLabel: AiStrings.download,
    );
    if (!context.mounted || input == null || input.trim().isEmpty) return;
    final tag = LocalModel.tagFrom(input);
    if (tag == null) {
      MessageBox.showError(context, AiStrings.inputIsNotAnOllamaModel(input));
      return;
    }
    await _pick(context, ref, tag);
  }

  /// The entry picking the model tagged [tag], [enabled] or not, showing
  /// [icon] (none when null) and the memory it needs when FIDE recommends
  /// it.
  static PopupMenuEntry<VoidCallback> _entry(
    BuildContext context,
    WidgetRef ref,
    String tag,
    IconData? icon, {
    required bool enabled,
  }) {
    final memory = LocalModel.ofTag(tag)?.minMemoryGb;
    return IconMenuItem(
      value: () => _pick(context, ref, tag),
      enabled: enabled,
      icon: icon,
      label: LocalModel.labelOf(tag),
      trailing: memory == null
          ? null
          : Text(
              AiStrings.memoryGbRam(memory),
              style: AppTextStyle.secondary(context),
            ),
    );
  }

  /// Makes the model tagged [tag] the one in use, downloading it first
  /// when Ollama hasn't, telling how it went.
  static Future<void> _pick(BuildContext context, WidgetRef ref, String tag) =>
      OllamaSetupAction.report(
        context,
        () => ref.read(ollamaStatusProvider.notifier).use(tag),
        OllamaStep.noModel.failedAction!,
      );
}
