import 'package:fide/constants/constants.dart';
import 'package:fide/models/language_catalog.dart';
import 'package:fide/providers/create_project_draft_notifier.dart';
import 'package:fide/widgets/check_list_tile.dart';
import 'package:fide/widgets/dropdown_menu_button.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/locale_badges.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/step_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The wizard's second step: whether to localize, which languages and the
/// default one, kept in [createProjectDraftProvider].
class CreateProjectStep2 extends ConsumerWidget {
  /// Creates the step.
  const CreateProjectStep2({super.key});

  /// This step's place in the wizard.
  static const int _stepNumber = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(createProjectDraftProvider);
    final notifier = ref.read(createProjectDraftProvider.notifier);
    // The title shows the project's folder
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xxLarge,
      children: [
        StepHeader(number: _stepNumber, title: 'Localization Settings'),
        CheckListTile(
          title: const Text('Localize the App'),
          subtitle: Text(
            draft.wantsLocalization ? 'Support multiple languages' : 'Use the default language only; localization can be added later',
          ),
          value: draft.wantsLocalization,
          onChanged: notifier.setWantsLocalization,
        ),
        if (draft.wantsLocalization) ...[
          const SectionTitle('Languages'),
          LocaleBadges(
            locales: draft.languages,
            defaultLocale: draft.defaultLanguage,
            onAdd: (language) => notifier.setLanguage(language, selected: true),
            onRemove: (language) =>
                notifier.setLanguage(language, selected: false),
          ),
          const SectionTitle('Default Language'),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: DropdownMenuButton<String>(
              tooltip: 'Default Language',
              initialValue: draft.defaultLanguage,
              itemBuilder: (_) => [
                for (final language in draft.languages)
                  IconMenuItem(
                    value: language,
                    icon: language == draft.defaultLanguage
                        ? Icons.check
                        : null,
                    label: LanguageCatalog.labelOf(language),
                  ),
              ],
              onSelected: notifier.setDefaultLanguage,
              label: Text(
                LanguageCatalog.labelOf(draft.defaultLanguage),
                style: AppTextStyle.body,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
