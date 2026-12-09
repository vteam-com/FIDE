part of 'repeated_settings_analyzer.dart';

/// Finds the [RepeatedSettingsFindingKind.sameEverywhere] findings:
/// settings every use of a widget gives the same value, each with where
/// that value can be its default.
class _SameEverywhereFinder {
  const _SameEverywhereFinder._();

  /// Settings every use of a widget gives the same value.
  static Iterable<RepeatedSettingsFinding> find(List<_WidgetCall> calls) sync* {
    final byWidget = RepeatedSettingsAnalyzer._groupBy(
      calls.where((call) => call.helper == null),
      (call) => call.widget,
    );
    for (final uses in byWidget.values) {
      if (uses.length < RepeatedSettingsAnalyzer.minUses ||
          RepeatedSettingsAnalyzer._fileCount(uses) <
              RepeatedSettingsAnalyzer.minFiles) {
        continue;
      }
      final first = uses.first;
      for (final MapEntry(key: setting, :value) in first.settings.entries) {
        if (uses.any((call) => call.settings[setting] != value)) continue;
        yield RepeatedSettingsFinding(
          kind: RepeatedSettingsFindingKind.sameEverywhere,
          widget: first.widget,
          setting: setting,
          variants: [
            RepeatedSettingsVariant(first.sources[setting]!, [
              for (final call in uses) call.location,
            ]),
          ],
          suggestion: _defaultOf(first, setting, calls),
          fixes: [
            if (_helperOf(first, setting, calls) case final helper?)
              ?_CloneFinder.helperFix(uses, helper),
          ],
        );
      }
    }
  }

  /// The helper among [calls] building [use]'s widget with its value of
  /// [setting]; null for none.
  static _WidgetCall? _helperOf(
    _WidgetCall use,
    String setting,
    List<_WidgetCall> calls,
  ) => calls
      .where(
        (call) =>
            call.helper != null &&
            call.widget == use.widget &&
            call.settings[setting] == use.settings[setting],
      )
      .firstOrNull;

  /// Where [use]'s widget can take [setting]'s value as a default: the
  /// helper of [calls] building it so, the project widget itself, the app
  /// theme for a widget with one, else a shared widget.
  static String _defaultOf(
    _WidgetCall use,
    String setting,
    List<_WidgetCall> calls,
  ) {
    if (_helperOf(use, setting, calls) case final helper?) {
      return _CloneFinder.useHelper(helper);
    }
    if (use.isProjectWidget) {
      return 'Make it the default of `$setting` in ${use.widget}';
    }
    return RepeatedSettingsAnalyzer.themedWidgets.contains(use.element.name)
        ? 'Set it once in the app theme'
        : 'Extract a shared widget setting it, as ${use.widget} has no theme';
  }
}
