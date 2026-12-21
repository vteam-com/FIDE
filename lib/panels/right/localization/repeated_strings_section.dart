import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/constants_class.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/localization_data.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/repeated_string.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/providers/repeated_strings_controller.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The strings written in several places of the project at [projectPath]:
/// the hardcoded ones [metrics] finds, each with where, and Share Strings,
/// naming each one once as a constant: the data ids in `DataKeys`, the
/// text users read, in a project that doesn't localize, in `AppStrings`;
/// then the English texts `arbRepeatsProvider` finds under several keys
/// of [arbTemplate], each with its keys. Each value is a branch, collapsed
/// until the user opens it.
class RepeatedStringsSection extends ConsumerStatefulWidget {
  /// Creates the section of [metrics]'s repeated strings.
  const RepeatedStringsSection({
    super.key,
    required this.projectPath,
    required this.metrics,
    this.arbTemplate,
  });

  /// The template ARB file, holding the repeated English texts' keys; null
  /// without one.
  final ArbFile? arbTemplate;

  /// fCheck's analysis of the project.
  final fcheck.ProjectMetrics metrics;

  /// Absolute path of the project.
  final String projectPath;

  @override
  ConsumerState<RepeatedStringsSection> createState() =>
      _RepeatedStringsSectionState();
}

class _RepeatedStringsSectionState
    extends ConsumerState<RepeatedStringsSection> {
  /// The values whose places are shown.
  final Set<String> _expanded = {};

  /// fCheck's analysis of the project.
  fcheck.ProjectMetrics get metrics => widget.metrics;

  /// Absolute path of the project.
  String get projectPath => widget.projectPath;

  @override
  Widget build(BuildContext context) {
    final repeated = ref.watch(repeatedStringsProvider);
    final template = widget.arbTemplate;
    final arbRepeats = template == null
        ? const <String, List<String>>{}
        : ref.watch(arbRepeatsProvider);
    return SectionPanel(
      title: LocalizationStrings.repeatedStrings,
      icon: Icons.format_quote,
      count: repeated.length + arbRepeats.length,
      rightWidget: repeated.isEmpty
          ? null
          : CompactTextButton(
              icon: AppIcon.fix,
              label: LocalizationStrings.shareStrings,
              onPressed: () => _share(repeated),
            ),
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.medium,
        children: [
          if (repeated.isEmpty && arbRepeats.isEmpty)
            const EmptyLabel(LocalizationStrings.noStringIsWrittenIn),
          if (repeated.isNotEmpty) ...[
            Text(
              metrics.usesLocalization
                  ? LocalizationStrings.repeatedDataIds
                  : LocalizationStrings.repeatedTexts,
              style: AppTextStyle.secondary(context),
            ),
            SectionList([for (final group in repeated) _branchOf(group)]),
          ],
          if (template != null && arbRepeats.isNotEmpty) ...[
            Text(
              LocalizationStrings.theSameEnglishTextUnderSeveral(
                p.basename(template.path),
              ),
              style: AppTextStyle.secondary(context),
            ),
            SectionList([
              for (final MapEntry(key: value, value: keys)
                  in arbRepeats.entries)
                _arbBranchOf(template, value, keys),
            ]),
          ],
        ],
      ),
    );
  }

  /// [group]'s value, how often it is written and in how many files,
  /// toggling the rows of its places.
  Widget _branchOf(RepeatedString group) => _branch(
    id: group.value,
    name: LocalizationStrings.repeatedStringPlaces(
      group.value,
      AppStrings.factSeparator,
      group.places.length.count(AppStrings.placeNoun),
      group.fileCount.count(AppStrings.fileNoun),
    ),
    children: () => [for (final place in group.places) _placeOf(group, place)],
  );

  /// The English [value] of [template] and how many of its [keys] hold it,
  /// toggling a row per key, a click away in the file.
  Widget _arbBranchOf(ArbFile template, String value, List<String> keys) =>
      _branch(
        id: '${template.path}:$value',
        name:
            "'$value'${AppStrings.factSeparator}"
            "${keys.length.count(AppStrings.keyNoun)}",
        children: () => [
          for (final key in keys)
            FileLocationRow(
              name: key,
              path: template.path,
              line: template.lineOf(key),
              rootPath: projectPath,
              icon: StringsView.localization.icon,
            ),
        ],
      );

  /// A branch named [name], opened and closed by its [id], building
  /// [children] when open.
  Widget _branch({
    required String id,
    required String name,
    required List<Widget> Function() children,
  }) {
    final isExpanded = _expanded.contains(id);
    return TreeBranch.toggled(
      name: name,
      isExpanded: isExpanded,
      onToggle: () => setState(() => _expanded.toggle(id)),
      children: children,
    );
  }

  /// The row of [place], one of [group]'s, a click away in the editor.
  Widget _placeOf(RepeatedString group, fcheck.HardcodedStringIssue place) =>
      FileLocationRow(
        name: p.relative(
          metrics.absolutePathOf(place.filePath),
          from: projectPath,
        ),
        path: metrics.absolutePathOf(place.filePath),
        line: place.lineNumber,
        rootPath: projectPath,
        icon: group.isData ? Icons.key : Icons.text_fields,
      );

  /// Names each of [repeated] once as a constant and refers to it in each
  /// place, the app blocked meanwhile, after the user confirms in the
  /// task's dialog, which then shows how it went.
  Future<void> _share(List<RepeatedString> repeated) async {
    final controller = ref.read(repeatedStringsControllerProvider);
    await BlockingTaskDialog.runToOutcome(
      context,
      title: LocalizationStrings.shareStrings,
      step: AppStrings.planning,
      run: (task) async {
        final confirmed = await task.confirm(
          LocalizationStrings.namesRepeatedStringsOnceAsConstantsData(
            repeated.length.count(LocalizationStrings.repeatedString),
            ConstantsClass.dataKeys.name,
            ConstantsClass.appStrings.name,
          ),
          confirmLabel: LocalizationStrings.shareStrings,
        );
        if (!confirmed || task.isCancelled) return null;
        return controller.share(projectPath, metrics, repeated, task: task);
      },
    );
  }
}
