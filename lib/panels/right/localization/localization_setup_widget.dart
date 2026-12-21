import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:material_ui/material_ui.dart';

/// The Localize panel of a project without localization: what Initialize
/// sets up, then how to use the strings it generates. Laid out as the
/// partly set up project's checklist is, so both read alike.
class LocalizationSetupWidget extends StatelessWidget {
  /// Creates the setup view, its button calling [onInitializeLocalization].
  const LocalizationSetupWidget({
    super.key,
    required this.onInitializeLocalization,
  });

  /// Sets localization up.
  final VoidCallback onInitializeLocalization;

  @override
  Widget build(BuildContext context) {
    return PanelScrollView(
      children: [
        const SectionTitle(LocalizationStrings.setupLocalization),
        Text(
          LocalizationStrings.yourFlutterProjectNeedsLocalization,
          style: AppTextStyle.body,
        ),
        initializeCard(onInitializeLocalization),
        const SectionTitle(LocalizationStrings.nextSteps),
        Text(
          LocalizationStrings.afterSetupUseAppLocalizationsOf,
          style: AppTextStyle.body,
        ),
      ],
    );
  }

  /// The card setting localization up, calling [onPressed]: shown here
  /// and as the next step of a project missing its ARB files, alike.
  static Widget initializeCard(VoidCallback onPressed) {
    return ActionCard.fix(
      title: LocalizationStrings.initializeLocalization,
      description:
          LocalizationStrings.automaticallyConfigureEverythingNeededFor,
      steps: const [
        LocalizationStrings.addFlutterLocalizationsIntlPackages,
        LocalizationStrings.createL10nDirectoryAndArb,
        LocalizationStrings.generateAppLocalizationsClass,
      ],
      label: LocalizationStrings.initialize,
      onPressed: onPressed,
    );
  }
}
