import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/constants_class.dart';
import 'package:fide/models/locale_number.dart';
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
import 'package:path/path.dart' as p;
import 'package:material_ui/material_ui.dart';

/// The hardcoded strings [metrics] finds written in several places of the
/// project at [projectPath], each with where, and Share Strings, naming
/// each one once as a constant: the data ids in `DataKeys`, the text
/// users read, in a project that doesn't localize, in `AppStrings`. Each
/// value is a branch, collapsed until the user opens it.
class RepeatedStringsSection extends ConsumerStatefulWidget {
  /// Creates the section of [metrics]'s repeated strings.
  const RepeatedStringsSection({
    super.key,
    required this.projectPath,
    required this.metrics,
  });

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
    return SectionPanel(
      title: 'Repeated Strings',
      icon: Icons.format_quote,
      count: repeated.length,
      rightWidget: repeated.isEmpty
          ? null
          : PrimaryButton(
              icon: AppIcon.fix,
              label: 'Share Strings',
              onPressed: () => _share(repeated),
            ),
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.small,
        children: [
          Text(
            repeated.isEmpty
                ? 'No string is written in several places'
                : metrics.usesLocalization
                ? 'Data ids written in several places: name each once, '
                      'so a typo in one copy can\'t break the code.'
                : 'Strings written in several places: name each once, so '
                      'the copies can\'t drift apart.',
            style: AppTextStyle.secondary(context),
          ),
          if (repeated.isNotEmpty) _list(repeated),
        ],
      ),
    );
  }

  /// A branch per value of [repeated], built as they scroll into view,
  /// in a height that leaves the panel's other content in view.
  Widget _list(List<RepeatedString> repeated) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: AppSize.sectionListMaxHeight),
    child: ListView.builder(
      shrinkWrap: true,
      itemCount: repeated.length,
      itemBuilder: (_ /*context*/, index) => _branchOf(repeated[index]),
    ),
  );

  /// [group]'s value, how often it is written and in how many files,
  /// toggling the rows of its places.
  Widget _branchOf(RepeatedString group) {
    final isExpanded = _expanded.contains(group.value);
    return TreeBranch(
      header: TreeRow(
        icon: ExpansionChevron(isExpanded: isExpanded),
        name:
            "'${group.value}' · ${group.places.length.count('place')} in "
            '${group.fileCount.count('file')}',
        nameStyle: AppTextStyle.code,
        highlighted: isExpanded,
        onTap: () => setState(
          () => isExpanded
              ? _expanded.remove(group.value)
              : _expanded.add(group.value),
        ),
      ),
      isExpanded: isExpanded,
      children: [for (final place in group.places) _placeOf(group, place)],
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
          confirmLabel: 'Share Strings',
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
