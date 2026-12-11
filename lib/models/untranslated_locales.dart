import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/quick_fix.dart';

/// The locales fCheck finds each ARB key untranslated in, by key, in
/// [metrics]: the keys Translate with AI ([QuickFix.translateKeys])
/// translates where; none for a key fCheck leaves out, such as one marked
/// not to be translated.
Map<String, Set<String>> untranslatedLocalesByKey(
  fcheck.ProjectMetrics metrics,
) {
  final locales = <String, Set<String>>{};
  for (final issue in metrics.localizationIssues) {
    for (final detail in issue.details) {
      if (QuickFix.translateKeys.solves(detail)) {
        (locales[detail.key] ??= {}).add(issue.languageCode);
      }
    }
  }
  return locales;
}
