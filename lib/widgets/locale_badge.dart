import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/language_catalog.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:material_ui/material_ui.dart';

/// A [locale]'s badge, such as `FR`, named by its tooltip, which says when
/// it is the app's default ([isDefault]): the one rendering of a locale,
/// among an app's locales (`LocaleBadges`) and before an ARB key's value.
class LocaleBadge extends StatelessWidget {
  /// Creates the badge of [locale].
  const LocaleBadge(this.locale, {super.key, this.isDefault = false});

  /// Whether [locale] is the one the app falls back to, such as the
  /// template ARB file's.
  final bool isDefault;

  /// The locale shown, such as `pt_BR`.
  final String locale;

  @override
  Widget build(BuildContext context) {
    final label = LanguageCatalog.labelOf(locale);
    return Tooltip(
      message: isDefault ? LocalizationStrings.labelTheDefault(label) : label,
      child: BadgeStatus.tone(
        StatusTone.neutral,
        text: LanguageCatalog.badgeOf(locale),
      ),
    );
  }
}
