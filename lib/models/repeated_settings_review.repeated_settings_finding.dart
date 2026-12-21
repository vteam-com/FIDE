part of 'repeated_settings_review.dart';

/// One repetition found: the [widget] built, the [setting] concerned and
/// the [variants] it is written as.
class RepeatedSettingsFinding {
  /// Creates a finding of [kind] about [widget].
  const RepeatedSettingsFinding({
    required this.kind,
    required this.widget,
    required this.variants,
    this.setting,
    this.suggestion,
    this.fixes = const [],
    this.noFixReason,
  });

  /// Why code can't fix this finding, when its [kind]'s reason doesn't
  /// hold; null to use [kind]'s.
  final String? noFixReason;

  /// Why code can't fix it, when it can't: [noFixReason], else its
  /// [kind]'s.
  String get noFix => noFixReason ?? kind.noFix;

  /// The deterministic fixes offered, one per way to remove the
  /// repetition; none when it takes a choice code cannot make.
  final List<SourceFix> fixes;

  /// What repeats.
  final RepeatedSettingsFindingKind kind;

  /// The setting that differs or repeats; null when the whole set of
  /// settings does.
  final String? setting;

  /// How to remove the repetition, when one fix is evident.
  final String? suggestion;

  /// The ways the code is written: one for a repetition, several for a
  /// drift.
  final List<RepeatedSettingsVariant> variants;

  /// The widget built, or the number for [RepeatedSettingsFindingKind.literal].
  final String widget;

  /// The finding's name: the widget and the setting concerned, such as
  /// `Icon · color`, or the number written.
  String get title {
    final setting = this.setting;
    if (kind == RepeatedSettingsFindingKind.literal) {
      return AnalyzerStrings.numberWidget(widget);
    }
    if (setting == null) return widget;
    final name = setting.startsWith(positionalPrefix)
        ? AnalyzerStrings.argumentValue(int.parse(setting.substring(1)) + 1)
        : setting;
    return '$widget${AppStrings.factSeparator}$name';
  }

  /// Prefix of a positional setting's name, followed by its 0-based index.
  static const String positionalPrefix = '#';

  /// The request asking the AI to remove the repetition: what repeats,
  /// each way it is written with where, and what to do.
  String get aiRequest {
    final setting = this.setting;
    final places = [
      for (final variant in variants)
        '- `${variant.source}` at ${variant.locations.join(', ')}',
    ];
    return [
      AnalyzerStrings.repeatedWidgetSettingsRequest(
        title,
        kind.label,
        widget,
        setting == null ? 'alike' : 'alike except for `$setting`',
        locationCount.count(AppStrings.placeNoun),
        fileCount.count(AppStrings.fileNoun),
      ),
      ...places,
      '${kind.aiTask}${suggestion == null ? '' : ' Hint: $suggestion.'}',
    ].join('\n');
  }

  /// How many places the finding covers.
  int get locationCount =>
      variants.fold(0, (count, variant) => count + variant.locations.length);

  /// How many files the finding covers.
  int get fileCount => {
    for (final variant in variants)
      for (final location in variant.locations) location.location.path,
  }.length;

  /// The finding as Markdown: its [title], what to do, then each way it
  /// is written with where.
  String get markdown => [
    '### $title',
    AnalyzerStrings.placesInFilesValue(
      locationCount.count(AppStrings.placeNoun),
      fileCount.count(AppStrings.fileNoun),
      suggestion == null ? '' : ': $suggestion',
    ),
    if (fixes.isEmpty) noFix,
    for (final variant in variants)
      [
        '```dart\n${variant.source}\n```',
        for (final location in variant.locations)
          switch (location.className) {
            final name? => '- $name — `$location`',
            null => '- `$location`',
          },
      ].join('\n'),
  ].join('\n\n');
}
