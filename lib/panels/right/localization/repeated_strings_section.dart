import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/constants_class.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/localization_data.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/repeated_string.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/blocking_task_dialog.dart';
import 'package:fide/widgets/expansion_chevron.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The strings written in several places of the project at [projectPath]:
/// the hardcoded ones [metrics] finds, each with where, and Share Strings,
/// naming each one once as a constant: the data ids in `DataKeys`, the
/// text users read, in a project that doesn't localize, in `AppStrings`;
/// then the English texts [arbRepeats] finds under several keys of
/// [arbTemplate], each with its keys. Each value is a branch, collapsed
/// until the user opens it.
class RepeatedStringsSection extends ConsumerStatefulWidget {
  /// Creates the section of [metrics]'s repeated strings.
  const RepeatedStringsSection({
    super.key,
    required this.projectPath,
    required this.metrics,
    this.arbTemplate,
    this.arbRepeats = const {},
  });

  /// The keys of each English text written under several of them in
  /// [arbTemplate].
  final Map<String, List<String>> arbRepeats;

  /// The template ARB file, holding [arbRepeats]' keys; null without one.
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
    final repeated = RepeatedString.allIn(metrics);
    final template = widget.arbTemplate;
    final arbRepeats = template == null
        ? const <String, List<String>>{}
        : widget.arbRepeats;
    return SectionPanel(
      title: 'Repeated Strings',
      icon: Icons.format_quote,
      count: repeated.length + arbRepeats.length,
      rightWidget: repeated.isEmpty
          ? null
          : PrimaryButton(
              icon: AppIcon.fix,
              label: AppStrings.shareStrings,
              onPressed: () => _share(repeated),
            ),
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.small,
        children: [
          if (repeated.isEmpty && arbRepeats.isEmpty)
            Text(
              'No string is written in several places',
              style: AppTextStyle.secondary(context),
            ),
          if (repeated.isNotEmpty) ...[
            Text(
              metrics.usesLocalization
                  ? AppStrings.dataIdsWrittenInSeveral
                  : AppStrings.stringsWrittenInSeveralPlaces,
              style: AppTextStyle.secondary(context),
            ),
            _list([for (final group in repeated) _branchOf(group)]),
          ],
          if (template != null && arbRepeats.isNotEmpty) ...[
            Text(
              'The same English text under several keys of '
              '${p.basename(template.path)}: each key is translated apart.',
              style: AppTextStyle.secondary(context),
            ),
            _list([
              for (final MapEntry(key: value, value: keys)
                  in arbRepeats.entries)
                _arbBranchOf(template, value, keys),
            ]),
          ],
        ],
      ),
    );
  }

  /// [branches], in a height that leaves the panel's other content in
  /// view.
  Widget _list(List<Widget> branches) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: AppSize.sectionListMaxHeight),
    child: ListView(shrinkWrap: true, children: branches),
  );

  /// [group]'s value, how often it is written and in how many files,
  /// toggling the rows of its places.
  Widget _branchOf(RepeatedString group) => _branch(
    id: group.value,
    name:
        "'${group.value}' · ${group.places.length.count('place')} in "
        '${group.fileCount.count('file')}',
    children: [for (final place in group.places) _placeOf(group, place)],
  );

  /// The English [value] of [template] and how many of its [keys] hold it,
  /// toggling a row per key, a click away in the file.
  Widget _arbBranchOf(ArbFile template, String value, List<String> keys) =>
      _branch(
        id: '${template.path}:$value',
        name: "'$value' · ${keys.length.count('key')}",
        children: [
          for (final key in keys)
            FileLocationRow(
              name: key,
              path: template.path,
              line: template.lineOf(key),
              rootPath: projectPath,
              icon: Icons.translate,
            ),
        ],
      );

  /// A branch named [name], opened and closed by its [id], showing
  /// [children] when open.
  Widget _branch({
    required String id,
    required String name,
    required List<Widget> children,
  }) {
    final isExpanded = _expanded.contains(id);
    return TreeBranch(
      header: TreeRow(
        icon: ExpansionChevron(isExpanded: isExpanded),
        name: name,
        nameStyle: AppTextStyle.code,
        highlighted: isExpanded,
        onTap: () => setState(
          () => isExpanded ? _expanded.remove(id) : _expanded.add(id),
        ),
      ),
      isExpanded: isExpanded,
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
  /// task's dialog.
  Future<void> _share(List<RepeatedString> repeated) async {
    final dataValues = {
      for (final group in repeated)
        if (group.isData) group.value,
    };
    final textValues = {
      for (final group in repeated)
        if (!group.isData) group.value,
    };
    final extractor = ref.read(stringConstantsExtractorProvider);
    final outcome = await BlockingTaskDialog.run<ActionOutcome?>(
      context,
      title: 'Share Strings',
      step: 'Planning…',
      run: (task) async {
        final confirmed = await task.confirm(
          'Names ${repeated.length.count('repeated string')} once as '
          'constants (data ids in ${ConstantsClass.dataKeys.name}, text in '
          '${ConstantsClass.appStrings.name}) and refers to them in each '
          'place.',
          confirmLabel: AppStrings.shareStrings,
        );
        if (!confirmed || task.isCancelled) return null;
        final data = await extractor.plan(
          projectPath,
          metrics,
          only: (string) => dataValues.contains(string.site.textParts.single),
        );
        final text = await extractor.plan(
          projectPath,
          metrics,
          into: ConstantsClass.appStrings,
          only: (string) => textValues.contains(string.site.textParts.single),
        );
        if (task.isCancelled) return null;
        task.report('Rewriting the strings…');
        final rewrite = await extractor.applyAll([
          (plan: data, selected: data.candidates),
          (plan: text, selected: text.candidates),
        ]);
        await ref
            .read(openDocumentsProvider.notifier)
            .reloadWritten(rewrite.changedFiles);
        return rewrite.rewritten == 0
            ? ActionOutcome.info(rewrite.summary)
            : ActionOutcome.success(rewrite.summary);
      },
    );
    if (outcome != null && mounted) {
      MessageBox.showOutcome(context, outcome);
    }
  }
}
