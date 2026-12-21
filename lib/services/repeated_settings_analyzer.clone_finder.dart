part of 'repeated_settings_analyzer.dart';

/// Finds the [RepeatedSettingsFindingKind.clone] findings: widgets built
/// with the same settings in several files, each fixed by a shared
/// widget or a helper building it.
class _CloneFinder {
  const _CloneFinder._();

  /// Widgets built with the same settings in several files, each fixed by
  /// a shared widget: an existing one, else one extracted under a name
  /// none of [takenNames].
  static Iterable<RepeatedSettingsFinding> find(
    List<_WidgetCall> calls,
    Set<String> takenNames,
  ) sync* {
    final builds = [
      for (final call in calls)
        if (call.shared != null) call,
    ];
    final groups = RepeatedSettingsAnalyzer._groupBy(
      calls.where(
        (call) =>
            call.settings.length >= RepeatedSettingsAnalyzer.minSettings &&
            call.helper == null,
      ),
      (call) => '${call.widget}(${call.key()})',
    );
    for (final group in groups.values) {
      if (RepeatedSettingsAnalyzer._fileCount(group) <
          RepeatedSettingsAnalyzer.minFiles) {
        continue;
      }
      // Only a widget the clones can be rewritten as is worth naming
      final use = _useSharedWidget(group, builds);
      final suggested = use?.built;
      final helper = _helperFor(group, calls);
      yield RepeatedSettingsFinding(
        kind: RepeatedSettingsFindingKind.clone,
        widget: group.first.widget,
        variants: [
          RepeatedSettingsVariant(group.first.display(), [
            for (final call in group) call.location,
          ]),
        ],
        suggestion: suggested == null
            ? helper == null
                  ? AnalyzerStrings.extractASharedWidget
                  : useHelper(helper)
            : AnalyzerStrings.useClassNamePathAddition(
                suggested.location.className,
                suggested.location.location.path,
                suggested.shared!.addition,
              ),
        fixes: [
          ?use?.fix ??
              (helper == null
                  ? _Extraction.fixOf(group, takenNames)
                  : helperFix(group, helper)),
        ],
        noFixReason: helper == null || use != null
            ? null
            : RepeatedSettingsAnalyzer.helperNoFix,
      );
    }
  }

  /// The helper among [calls] (a top-level function returning the widget
  /// it builds, such as `scaleDown`) building [group]'s widget with some
  /// of its settings, the others its parameters; null for none.
  static _WidgetCall? _helperFor(
    List<_WidgetCall> group,
    List<_WidgetCall> calls,
  ) {
    final first = group.first;
    return calls
        .where(
          (call) =>
              call.helper != null &&
              call.widget == first.widget &&
              call.settings.isNotEmpty &&
              call.settings.entries.every(
                (setting) => first.settings[setting.key] == setting.value,
              ),
        )
        .firstOrNull;
  }

  /// The fix rewriting each of [uses] [helper]'s function can stand for
  /// as a call to it; null when it can stand for none.
  static SourceFix? helperFix(List<_WidgetCall> uses, _WidgetCall helper) {
    final function = helper.helper!;
    final edits = [for (final use in uses) ?function.rewrite(use, helper)];
    return edits.isEmpty ? null : SourceFix(function.label, edits);
  }

  /// The suggestion to call [helper]'s function instead.
  static String useHelper(_WidgetCall helper) =>
      AnalyzerStrings.callHelperNamePathWhichBuildsIt(
        helper.helper!.name,
        helper.location.location.path,
      );

  /// The fix rewriting the clones of [group] as calls to a shared widget,
  /// with the call its `build` returns: one of [builds] building the same
  /// widget with some of the group's settings, the others passed to its
  /// parameters, such as a `TruncatedText(name, style: …)` for a
  /// `Text(name, style: …, maxLines: 1, overflow: …)`; the group's own
  /// first. Null when no clone maps onto such a widget's constructor.
  /// The shared widget's own code is left alone, lest it build itself.
  static ({SourceFix fix, _WidgetCall built})? _useSharedWidget(
    List<_WidgetCall> group,
    List<_WidgetCall> builds,
  ) {
    final settings = group.first.settings;
    final candidates = {
      ...group.where((call) => call.shared != null),
      ...builds.where(
        (built) =>
            built.widget == group.first.widget &&
            built.settings.isNotEmpty &&
            built.settings.entries.every(
              (setting) => settings[setting.key] == setting.value,
            ),
      ),
    };
    for (final built in candidates) {
      final shared = built.shared!;
      final edits = [
        for (final call in group)
          if (call.location.className != shared.name)
            ?shared.rewrite(call, built),
      ];
      if (edits.isNotEmpty) {
        return (fix: SourceFix(shared.label, edits), built: built);
      }
    }
    return null;
  }
}
