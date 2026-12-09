part of 'repeated_settings_analyzer.dart';

/// Finds the [RepeatedSettingsFindingKind.drift] findings: widgets built
/// alike except for one setting, across files, its values copies that
/// drifted apart rather than choices of a design system.
class _DriftFinder {
  const _DriftFinder._();

  /// A setting picking one value of the design system: a token such as
  /// `AppTextStyle.body` or `AppTextStyle.secondary($)`, an enum value,
  /// a number, or a constant named for its place, such as `_logoSize`. Variants made only of these are choices, not drift.
  static final RegExp _tokenPattern = RegExp(
    r'^(?:[A-Z]\w*(?:\.\w+)+(?:\(\$\))?|-?[\d.]+|_?[a-z]\w*)$',
  );

  /// A named argument in normalized code: `fontSize` in `(fontSize:8)`.
  static final RegExp _argumentName = RegExp(r'[(,](\w+):');

  /// Widgets built alike except for one setting, across files.
  static Iterable<RepeatedSettingsFinding> find(List<_WidgetCall> calls) sync* {
    final groups = <String, List<_WidgetCall>>{};
    final settingOf = <String, String>{};
    for (final call in calls) {
      if (call.settings.length < RepeatedSettingsAnalyzer.minSettings) {
        continue;
      }
      for (final setting in call.settings.keys) {
        if (call.choices.contains(setting)) continue;
        final key = '${call.widget}(${call.key(except: setting)}, $setting: ?)';
        groups.putIfAbsent(key, () => []).add(call);
        settingOf[key] = setting;
      }
    }
    for (final MapEntry(:key, value: group) in groups.entries) {
      final setting = settingOf[key]!;
      final variants = RepeatedSettingsAnalyzer._groupBy(
        group,
        (call) => call.settings[setting]!,
      );
      if (variants.length < RepeatedSettingsAnalyzer.minFiles ||
          variants.length > RepeatedSettingsAnalyzer.maxDriftVariants ||
          RepeatedSettingsAnalyzer._fileCount(group) <
              RepeatedSettingsAnalyzer.minFiles ||
          variants.keys.every(_tokenPattern.hasMatch) ||
          !_setAlike(variants.keys)) {
        continue;
      }
      final ranked = variants.values.toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      yield RepeatedSettingsFinding(
        kind: RepeatedSettingsFindingKind.drift,
        widget: group.first.widget,
        setting: setting,
        variants: [
          for (final variant in ranked)
            RepeatedSettingsVariant(variant.first.sources[setting]!, [
              for (final call in variant) call.location,
            ]),
        ],
      );
    }
  }

  /// Whether [values], normalized, set the same thing: none names an
  /// argument, as `$ ?? $` and `readable($)`, or one argument name is in
  /// all, as `TextStyle(fontFamily: …)` in each; `TextStyle(fontSize: …)`
  /// and `TextStyle(color: …)` are two styles, not copies.
  static bool _setAlike(Iterable<String> values) {
    final names = [
      for (final value in values)
        {for (final match in _argumentName.allMatches(value)) match.group(1)},
    ];
    if (names.every((set) => set.isEmpty)) return true;
    return names.reduce((a, b) => a.intersection(b)).isNotEmpty;
  }
}
