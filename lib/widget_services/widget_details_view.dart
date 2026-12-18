import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/widget_details.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/widget_inspector_notifier.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The widget picked in [platform]'s app debugged: the line creating it,
/// opening at a click; how it is laid out (its size, the constraints its
/// parent gives it, its flex in a `Row` or `Column`); the quality issues
/// found on its line, each its [IssueRow]; then its properties.
class WidgetDetailsView extends ConsumerWidget {
  /// Creates the details of the widget picked in [platform]'s app.
  const WidgetDetailsView({super.key, required this.platform});

  /// Digits after the point of a size that is not a whole number.
  static const int _sizeDecimals = 1;

  /// The platform whose app is inspected.
  final FlutterPlatform platform;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inspector = ref.watch(widgetInspectorProvider(platform));
    final node = inspector.selected;
    if (node == null) return const EmptyLabel(AppStrings.inspectorNoPick);
    final location = node.location;
    final details = inspector.details;
    final layout = details == null ? const <String>[] : _layoutOf(details);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (location != null) ...[
          LocationRow(
            icon: const Icon(AppIcon.selectWidget),
            name: node.type,
            path: location.path,
            line: location.line,
            rootPath: ref.watch(currentProjectPathProvider),
            onTap: () => openFileAtLine(
              ref.read,
              location.path,
              location.line,
              column: location.column,
            ),
          ),
          for (final issue in ref.watch(
            qualityIssueIndexProvider.select(
              (index) => index.issuesAt(location.path, location.line),
            ),
          ))
            IssueRow(issue),
        ],
        if (details == null)
          const EmptyLabel(AppStrings.inspectorReadingDetails)
        else ...[
          if (layout.isNotEmpty)
            TreeRow(
              icon: const Icon(Icons.aspect_ratio),
              name: layout.join(AppStrings.factSeparator),
              note: layout.join('\n'),
            ),
          for (final property in details.properties)
            TreeRow(
              icon: const SizedBox.square(dimension: AppIconSize.medium),
              name: '${property.name}: ${property.value}',
              nameStyle: AppTextStyle.code,
              note: property.value,
            ),
        ],
      ],
    );
  }

  /// The facts of how [details]' widget is laid out: its size, its
  /// constraints, then its flex.
  static List<String> _layoutOf(WidgetDetails details) {
    final width = details.width;
    final height = details.height;
    final flexFactor = details.flexFactor;
    return [
      if (width != null && height != null)
        AppStrings.widgetSize(_dimension(width), _dimension(height)),
      ?details.constraints,
      if (flexFactor != null)
        AppStrings.widgetFlex(flexFactor, details.flexFit ?? ''),
    ];
  }

  /// [value] in logical pixels, without a decimal when whole, `∞` when
  /// unbounded.
  static String _dimension(double value) => !value.isFinite
      ? AppStrings.unbounded
      : value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(_sizeDecimals);
}
