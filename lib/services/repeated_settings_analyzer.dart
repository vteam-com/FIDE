import 'dart:isolate';
import 'dart:math' as math;

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/scope.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/repeated_settings_review.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/dart_references.dart';
import 'package:fide/services/file_layout_analyzer.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/widget_states.dart';
import 'package:path/path.dart' as p;

part 'repeated_settings_analyzer.argument.dart';
part 'repeated_settings_analyzer.call_collector.dart';
part 'repeated_settings_analyzer.constant.dart';
part 'repeated_settings_analyzer.extraction.dart';
part 'repeated_settings_analyzer.helper.dart';
part 'repeated_settings_analyzer.literal_use.dart';
part 'repeated_settings_analyzer.shared_widget.dart';
part 'repeated_settings_analyzer.source_file.dart';
part 'repeated_settings_analyzer.state_finder.dart';
part 'repeated_settings_analyzer.widget_call.dart';

/// Finds the widget settings a Flutter project repeats, the Repeated Widget Settings review's
/// findings: knowing every project is a Flutter app, it compares only the
/// styling settings of the widgets built (sizes, colors, text styles,
/// paddings, icons, enums…), never their content (children, text,
/// callbacks), and skips layout widgets, whose repetition is no concern.
///
/// A setting reading the widget's own state (its fields, parameters and
/// locals) is compared by shape only, so `Icon(icon, size: AppIconSize.medium)`
/// matches whatever `icon` is.
///
/// Each place says whether it is in a view or in a widget, as the File
/// Layout review tells them apart ([FileLayoutAnalyzer.viewsOf]), never by
/// the folder it is in.
///
/// Evaluation: FIDE finds these itself for now; once they prove useful,
/// the analysis moves into fCheck.
class RepeatedSettingsAnalyzer {
  /// Creates a stateless analyzer.
  const RepeatedSettingsAnalyzer();

  /// The scheme of a package library's URI.
  static const String _packageScheme = 'package';

  /// Fewest files a repetition spans to be reported.
  static const int minFiles = 2;

  /// Fewest styling settings a widget needs for its settings to count as
  /// a configuration worth sharing.
  static const int minSettings = 2;

  /// A setting picking one value of the design system: a token such as
  /// `AppTextStyle.body` or `AppTextStyle.secondary($)`, an enum value,
  /// a number, or a constant named for its place, such as `_logoSize`. Variants made only of these are choices, not drift.
  static final RegExp _tokenPattern = RegExp(
    r'^(?:[A-Z]\w*(?:\.\w+)+(?:\(\$\))?|-?[\d.]+|_?[a-z]\w*)$',
  );

  /// Most variants a drift has: more is a palette of choices, such as the
  /// text styles of a design system, not copies that drifted apart.
  static const int maxDriftVariants = 3;

  /// Most constants suggested for one number.
  static const int maxSuggestions = 3;

  /// A word of a camel-cased name: `App`, `Icon`, `Size`.
  static final RegExp _wordPattern = RegExp('[A-Z]?[a-z]+|[A-Z]+(?![a-z])');

  /// Why a clone a helper builds has no fix: no place maps onto it.
  static const String helperNoFix =
      'No automatic fix: no place maps onto the helper\'s parameters.';

  /// Flutter widgets with a theme, or an inherited default, that sets
  /// their settings for the whole app: `Text` by `DefaultTextStyle`,
  /// `Icon` by `IconTheme`. Any other widget has no default to set.
  static const Set<String> themedWidgets = {
    'AppBar',
    'Badge',
    'BottomNavigationBar',
    'Card',
    'Checkbox',
    'Chip',
    'CircularProgressIndicator',
    'Dialog',
    'Divider',
    'DropdownMenu',
    'ElevatedButton',
    'FilledButton',
    'FloatingActionButton',
    'Icon',
    'IconButton',
    'InputDecorator',
    'LinearProgressIndicator',
    'ListTile',
    'NavigationBar',
    'NavigationRail',
    'OutlinedButton',
    'PopupMenuButton',
    'Radio',
    'Scrollbar',
    'SegmentedButton',
    'Slider',
    'SnackBar',
    'Switch',
    'TabBar',
    'Text',
    'TextButton',
    'TextField',
    'Tooltip',
    'VerticalDivider',
  };

  /// Fewest uses of a widget giving a setting the same value for that
  /// value to be its default.
  static const int minUses = 3;

  /// Reviews the `lib` folder of the project at [projectPath], resolved
  /// against the Dart SDK at [sdkPath], off the UI thread.
  Future<RepeatedSettingsReview> review(String projectPath, String sdkPath) =>
      Isolate.run(() => _review(projectPath, sdkPath));

  /// [review]'s work, on the background isolate: finds the views, resolves
  /// every Dart file of `lib`, collects the widgets built, then derives
  /// each kind of finding from them.
  static Future<RepeatedSettingsReview> _review(
    String projectPath,
    String sdkPath,
  ) async {
    final collection = AnalysisContextCollection(
      includedPaths: [p.join(projectPath, AppStrings.lib)],
      sdkPath: sdkPath,
    );
    final collector = _CallCollector(
      projectPath,
      views: const FileLayoutAnalyzer().viewsOf(projectPath),
    );
    var fileCount = 0;
    // The dependencies between the files, so no fix adds a Layers issue
    final edges = <String, Set<String>>{};
    String? packageName;
    for (final context in collection.contexts) {
      final paths = context.contextRoot.analyzedFiles().toList()..sort();
      for (final path in paths) {
        if (!ParsedSourceFile.isHandWrittenDart(path)) continue;
        final result = await context.currentSession.getResolvedUnit(path);
        if (result is! ResolvedUnitResult) continue;
        fileCount++;
        collector.collect(result);
        final library = result.libraryElement.uri;
        packageName ??= library.isScheme(_packageScheme)
            ? library.pathSegments.first
            : null;
        final relative = ProjectPaths(projectPath).relativeOf(path);
        edges[relative] = ImportGraph.dependenciesIn(
          relative,
          result.unit,
          packageName: packageName,
        );
      }
    }
    final calls = collector.calls;
    final findings = [
      ..._clones(calls, collector.takenNames),
      ..._drifts(calls),
      ..._sameEverywhere(calls),
      ..._literals(collector.literals, collector.constants),
    ]..sort((a, b) => b.locationCount.compareTo(a.locationCount));
    return RepeatedSettingsReview(
      findings: findings,
      widgetCount: calls.length,
      fileCount: fileCount,
      takenNames: collector.takenNames,
      graph: ImportGraph(edges),
      packageName: packageName,
    );
  }

  /// Widgets built with the same settings in several files, each fixed by
  /// a shared widget: an existing one, else one extracted under a name
  /// none of [takenNames].
  static Iterable<RepeatedSettingsFinding> _clones(
    List<_WidgetCall> calls,
    Set<String> takenNames,
  ) sync* {
    final builds = [
      for (final call in calls)
        if (call.shared != null) call,
    ];
    final groups = _groupBy(
      calls.where(
        (call) => call.settings.length >= minSettings && call.helper == null,
      ),
      (call) => '${call.widget}(${call.key()})',
    );
    for (final group in groups.values) {
      if (_fileCount(group) < minFiles) continue;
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
                  ? 'Extract a shared widget'
                  : _useHelper(helper)
            : 'Use ${suggested.location.className} '
                  '(${suggested.location.path})${suggested.shared!.addition}',
        fixes: [
          ?use?.fix ??
              (helper == null
                  ? _Extraction.fixOf(group, takenNames)
                  : _helperFix(group, helper)),
        ],
        noFixReason: helper == null || use != null ? null : helperNoFix,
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
  static RepeatedSettingsFix? _helperFix(
    List<_WidgetCall> uses,
    _WidgetCall helper,
  ) {
    final function = helper.helper!;
    final edits = [for (final use in uses) ?function.rewrite(use, helper)];
    return edits.isEmpty ? null : RepeatedSettingsFix(function.label, edits);
  }

  /// The suggestion to call [helper]'s function instead.
  static String _useHelper(_WidgetCall helper) =>
      'Call ${helper.helper!.name}() (${helper.location.path}), which builds it';

  /// The fix rewriting the clones of [group] as calls to a shared widget,
  /// with the call its `build` returns: one of [builds] building the same
  /// widget with some of the group's settings, the others passed to its
  /// parameters, such as a `TruncatedText(name, style: …)` for a
  /// `Text(name, style: …, maxLines: 1, overflow: …)`; the group's own
  /// first. Null when no clone maps onto such a widget's constructor.
  /// The shared widget's own code is left alone, lest it build itself.
  static ({RepeatedSettingsFix fix, _WidgetCall built})? _useSharedWidget(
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
        return (fix: RepeatedSettingsFix(shared.label, edits), built: built);
      }
    }
    return null;
  }

  /// Widgets built alike except for one setting, across files.
  static Iterable<RepeatedSettingsFinding> _drifts(
    List<_WidgetCall> calls,
  ) sync* {
    final groups = <String, List<_WidgetCall>>{};
    final settingOf = <String, String>{};
    for (final call in calls) {
      if (call.settings.length < minSettings) continue;
      for (final setting in call.settings.keys) {
        if (call.choices.contains(setting)) continue;
        final key = '${call.widget}(${call.key(except: setting)}, $setting: ?)';
        groups.putIfAbsent(key, () => []).add(call);
        settingOf[key] = setting;
      }
    }
    for (final MapEntry(:key, value: group) in groups.entries) {
      final setting = settingOf[key]!;
      final variants = _groupBy(group, (call) => call.settings[setting]!);
      if (variants.length < minFiles ||
          variants.length > maxDriftVariants ||
          _fileCount(group) < minFiles ||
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

  /// A named argument in normalized code: `fontSize` in `(fontSize:8)`.
  static final RegExp _argumentName = RegExp(r'[(,](\w+):');

  /// Settings every use of a widget gives the same value.
  static Iterable<RepeatedSettingsFinding> _sameEverywhere(
    List<_WidgetCall> calls,
  ) sync* {
    final byWidget = _groupBy(
      calls.where((call) => call.helper == null),
      (call) => call.widget,
    );
    for (final uses in byWidget.values) {
      if (uses.length < minUses || _fileCount(uses) < minFiles) continue;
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
              ?_helperFix(uses, helper),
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
      return _useHelper(helper);
    }
    if (use.isProjectWidget) {
      return 'Make it the default of `$setting` in ${use.widget}';
    }
    return themedWidgets.contains(use.element.name)
        ? 'Set it once in the app theme'
        : 'Extract a shared widget setting it, as ${use.widget} has no theme';
  }

  /// Numbers in styling settings equal to a constant of the project, each
  /// with a fix per constant it may stand for.
  static Iterable<RepeatedSettingsFinding> _literals(
    List<_LiteralUse> uses,
    Map<num, List<_Constant>> constants,
  ) sync* {
    final suggested = [
      for (final use in uses)
        if (_closest(constants[use.value], use) case final matches
            when matches.isNotEmpty)
          (use: use, constants: matches),
    ];
    final groups = _groupBy(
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
        suggestion:
            'Use ${[for (final constant in matches) constant.name].join(' or ')}',
        fixes: [
          for (final constant in matches)
            RepeatedSettingsFix('Use ${constant.name}', [
              for (final match in group) constant.editOf(match.use),
            ]),
        ],
      );
    }
  }

  /// The constants among [candidates] of [use]'s type whose name has
  /// every word of its setting's (`AppBorderRadius` for a `borderRadius`,
  /// not for a `blurRadius`), ranked by the words they share with its
  /// context, at most [maxSuggestions]. None when no name says what the
  /// setting is, the value then being a coincidence.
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
    ].take(maxSuggestions).toList();
  }

  /// The lowercase words of camel-cased, dotted or spaced [text].
  static Set<String> _wordsOf(String text) => {
    for (final match in _wordPattern.allMatches(text)) match[0]!.toLowerCase(),
  };

  /// How many files [calls] are in.
  static int _fileCount(Iterable<_WidgetCall> calls) =>
      {for (final call in calls) call.location.path}.length;

  /// [items] grouped by [keyOf], in first-seen order.
  static Map<String, List<T>> _groupBy<T>(
    Iterable<T> items,
    String Function(T item) keyOf,
  ) {
    final groups = <String, List<T>>{};
    for (final item in items) {
      groups.putIfAbsent(keyOf(item), () => []).add(item);
    }
    return groups;
  }
}
