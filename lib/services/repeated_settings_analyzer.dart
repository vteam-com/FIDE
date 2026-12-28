import 'dart:math' as math;

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/scope.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/dart/element/type_system.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/repeated_settings_review.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/stateless_widget_code.dart';
import 'package:fide/models/text_case.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/dart_references.dart';
import 'package:fide/services/file_layout_analyzer.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/resolved_code_runner.dart';
import 'package:fide/services/resolved_units.dart';
import 'package:fide/services/widget_extraction.dart';
import 'package:fide/services/widget_kinds.dart';
import 'package:fide/services/widget_states.dart';
import 'package:path/path.dart' as p;

part 'repeated_settings_analyzer.argument.dart';
part 'repeated_settings_analyzer.call_collector.dart';
part 'repeated_settings_analyzer.call_site.dart';
part 'repeated_settings_analyzer.clone_finder.dart';
part 'repeated_settings_analyzer.constant.dart';
part 'repeated_settings_analyzer.drift_finder.dart';
part 'repeated_settings_analyzer.extraction.dart';
part 'repeated_settings_analyzer.helper.dart';
part 'repeated_settings_analyzer.literal_finder.dart';
part 'repeated_settings_analyzer.literal_use.dart';
part 'repeated_settings_analyzer.node_lister.dart';
part 'repeated_settings_analyzer.project_scan.dart';
part 'repeated_settings_analyzer.replacement.dart';
part 'repeated_settings_analyzer.same_everywhere_finder.dart';
part 'repeated_settings_analyzer.setting_code.dart';
part 'repeated_settings_analyzer.setting_types.dart';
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

  /// Fewest files a repetition spans to be reported.
  static const int minFiles = 2;

  /// Fewest styling settings a widget needs for its settings to count as
  /// a configuration worth sharing.
  static const int minSettings = 2;

  /// Most variants a drift has: more is a palette of choices, such as the
  /// text styles of a design system, not copies that drifted apart.
  static const int maxDriftVariants = 3;

  /// Most constants suggested for one number.
  static const int maxSuggestions = 3;

  /// Why a clone a helper builds has no fix: no place maps onto it.
  static const String helperNoFix = AnalyzerStrings.noAutomaticFixNoPlace;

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

  /// Reviews the `lib` folder of the project at [projectPath], its code
  /// resolved off the UI thread by [runner].
  Future<RepeatedSettingsReview> review(
    String projectPath,
    ResolvedCodeRunner runner,
  ) => runner.runResolved((units) => reviewResolved(projectPath, units));

  /// The review of the `lib` folder of the project at [projectPath], its
  /// code resolved by [units]: finds the views, collects the widgets
  /// every Dart file of `lib` builds, then derives each kind of finding
  /// from them.
  static Future<RepeatedSettingsReview> reviewResolved(
    String projectPath,
    ResolvedUnits units,
  ) async {
    final scan = await _ProjectScan.of(projectPath, units);
    final collector = scan.collector;
    final calls = collector.calls;
    final findings = [
      ..._CloneFinder.find(calls, collector.takenNames),
      ..._DriftFinder.find(calls),
      ..._SameEverywhereFinder.find(calls),
      ..._LiteralFinder.find(collector.literals, collector.constants),
    ]..sort((a, b) => b.locationCount.compareTo(a.locationCount));
    return RepeatedSettingsReview(
      findings: findings,
      widgetCount: calls.length,
      fileCount: scan.fileCount,
      takenNames: collector.takenNames,
      graph: scan.graph,
      packageName: scan.packageName,
    );
  }

  /// How many files [calls] are in.
  static int _fileCount(Iterable<_WidgetCall> calls) =>
      {for (final call in calls) call.location.location.path}.length;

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
