part of 'repeated_settings_analyzer.dart';

/// Finds the [RepeatedSettingsFindingKind.literal] findings: numbers in
/// styling settings equal to a constant of the project whose name says
/// what the setting is.
class _LiteralFinder {
  const _LiteralFinder._();

  /// A word of a camel-cased name: `App`, `Icon`, `Size`.
  static final RegExp _wordPattern = RegExp('[A-Z]?[a-z]+|[A-Z]+(?![a-z])');

  /// Numbers in styling settings equal to a constant of the project, each
  /// with a fix per constant it may stand for.
  static Iterable<RepeatedSettingsFinding> find(
    List<_LiteralUse> uses,
    Map<num, List<_Constant>> constants,
  ) sync* {
    final suggested = [
      for (final use in uses)
        if (_closest(constants[use.value], use) case final matches
            when matches.isNotEmpty)
          (use: use, constants: matches),
    ];
    final groups = RepeatedSettingsAnalyzer._groupBy(
      suggested,
      (match) =>
          '${match.use.value} '
          '${[for (final constant in match.constants) constant.name]}',
    );
    for (final group in groups.values) {
      final matches = group.first.constants;
      yield RepeatedSettingsFinding(
        kind: RepeatedSettingsFindingKind.literal,
        widget: group.first.use.source,
        variants: [
          RepeatedSettingsVariant(group.first.use.source, [
            for (final match in group) match.use.location,
          ]),
        ],
        suggestion: AnalyzerStrings.useName(
          [for (final constant in matches) constant.name].join(AppStrings.or),
        ),
        fixes: [
          for (final constant in matches)
            SourceFix(AnalyzerStrings.useName(constant.name), [
              for (final match in group) constant.editOf(match.use),
            ]),
        ],
      );
    }
  }

  /// The constants among [candidates] of [use]'s type whose name has
  /// every word of its setting's (`AppBorderRadius` for a `borderRadius`,
  /// not for a `blurRadius`), ranked by the words they share with its
  /// context, at most [RepeatedSettingsAnalyzer.maxSuggestions]. None when
  /// no name says what the setting is, the value then being a
  /// coincidence.
  static List<_Constant> _closest(
    List<_Constant>? candidates,
    _LiteralUse use,
  ) {
    final settingWords = _wordsOf(use.setting);
    if (candidates == null || settingWords.isEmpty) return const [];
    final words = _wordsOf(use.context);
    final scores = {
      for (final constant in candidates)
        if (constant.type == use.type &&
            _wordsOf(constant.name).containsAll(settingWords))
          constant: _wordsOf(constant.name).where(words.contains).length,
    };
    final best = scores.values.fold(0, math.max);
    if (best == 0) return const [];
    return [
      for (final MapEntry(key: constant, value: score) in scores.entries)
        if (score == best) constant,
    ].take(RepeatedSettingsAnalyzer.maxSuggestions).toList();
  }

  /// The lowercase words of camel-cased, dotted or spaced [text].
  static Set<String> _wordsOf(String text) => {
    for (final match in _wordPattern.allMatches(text)) match[0]!.toLowerCase(),
  };
}
