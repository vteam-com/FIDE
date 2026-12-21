import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/dialogs/quick_fix_prompts.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/language_catalog.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/localization_data.dart';
import 'package:fide/models/localization_state.dart';
import 'package:fide/models/localization_status.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/panels/right/localization/localization_entry_widget.dart';
import 'package:fide/panels/right/localization/localization_setup_widget.dart';
import 'package:fide/panels/right/localization/repeated_strings_section.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/localization_controller.dart';
import 'package:fide/providers/quick_fix_controller.dart';
import 'package:fide/providers/repeated_strings_controller.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/widget_services/issue_section.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/bullet_list.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/filter_field.dart';
import 'package:fide/widgets/locale_badges.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/row_text_indent.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The Strings tab's Localization view: the open project's localization
/// setup, locales and ARB keys, its unlocalized and repeated strings,
/// rendering [localizationControllerProvider] and calling its actions.
class LocalizationPanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const LocalizationPanel({super.key});

  @override
  ConsumerState<LocalizationPanel> createState() => _LocalizationPanelState();
}

class _LocalizationPanelState extends ConsumerState<LocalizationPanel> {
  /// Names the split of the sections and the keys.
  static const String _splitId = 'strings';

  /// Names the pane of the sections above the keys.
  static const String _sectionsPaneId = 'sections';

  final TextEditingController _filterController = TextEditingController();
  String _filterQuery = '';

  /// The controller behind the panel's actions.
  LocalizationController get _controller =>
      ref.read(localizationControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _filterController.addListener(_onFilterChanged);
  }

  @override
  void dispose() {
    _filterController.removeListener(_onFilterChanged);
    _filterController.dispose();
    super.dispose();
  }

  void _onFilterChanged() {
    setState(() => _filterQuery = _filterController.text);
  }

  /// Runs [run], titled [title], at [step] first, in its
  /// [BlockingTaskDialog], which shows its steps then how it ended; the
  /// outcome, once the user closed the dialog.
  Future<ActionOutcome?> _run(
    String title,
    String step,
    Future<ActionOutcome?> Function(BlockingTask task) run,
  ) => BlockingTaskDialog.runToOutcome(
    context,
    title: title,
    step: step,
    run: run,
  );

  /// Sets localization up, showing each step as it starts.
  void _initializeLocalization() => _run(
    LocalizationStrings.initializeLocalization,
    AppStrings.settingUpLocalization,
    (task) => _controller.initialize(onStep: task.report),
  );

  /// Wires the generated localizations into the app widget.
  void _wireApp() => _run(
    LocalizationStrings.wireApp,
    LocalizationStrings.wiringApp,
    (_) => _controller.wireApp(),
  );

  /// Runs `flutter gen-l10n`.
  void _generateLocalizationClasses() => _run(
    LocalizationStrings.generateLocalizationClasses,
    LocalizationStrings.runningGenL10n,
    (_) => _controller.generateClasses(),
  );

  /// Adds [locale], then translates its strings with the local model, as
  /// Translate with AI does: picking the language asked for them, so no
  /// second question.
  Future<void> _addLocale(String locale) async {
    final name = LanguageCatalog.nameOf(locale);
    final outcome = await _run(
      LocalizationStrings.addNamed(name),
      LocalizationStrings.addingLocale(name),
      (_) => _controller.addLocale(locale),
    );
    // Translate with AI, which fCheck's fresh analysis tells the keys to
    // translate, leaving out those marked not to be
    if ((outcome?.succeeded ?? false) && mounted) {
      applyQuickFix(context, ref, QuickFix.translateKeys, confirmed: true);
    }
  }

  /// Removes [locale] once the user confirms deleting its ARB file, in
  /// the task's dialog.
  Future<void> _removeLocale(String locale) async {
    final file = ref.read(localizationControllerProvider).arbFileOf(locale);
    if (file == null) return;
    final name = LanguageCatalog.nameOf(locale);
    await _run(
      LocalizationStrings.removeNamed(name),
      LocalizationStrings.removingLocale(name),
      (task) async {
        final confirmed = await task.confirm(
          LocalizationStrings.removeLocaleConfirmation(
            p.basename(file.path),
            file.entries.length.count(AppStrings.translationNoun),
            name,
          ),
          confirmLabel: AppStrings.remove,
        );
        if (!confirmed || task.isCancelled) return null;
        return _controller.removeLocale(locale);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final projectRoot = ref.watch(currentProjectRootProvider);
    final state = ref.watch(localizationControllerProvider);

    if (projectRoot == null) {
      return const NoProjectPlaceholder();
    }

    if (state.loadError case final loadError?) {
      // The tab header's RefreshButton checks again
      return EmptyState.error(message: loadError);
    }

    final statusView = _buildStatusContent(state);
    final issues = ref.watch(stringIssuesProvider);
    final metrics = ref.watch(projectOverviewProvider).value?.code;
    final sections = [
      if (state.arbFiles.isNotEmpty) _localesSection(state),
      // Without localization, no string issue means nothing: the setup says
      // what to do
      if (issues != null &&
          (issues.isNotEmpty || (metrics?.usesLocalization ?? false)))
        IssueSection(
          title: LocalizationStrings.unlocalizedStrings,
          icon: StringsView.localization.icon,
          count: ref.watch(stringIssueCountProvider),
          issues: issues,
          emptyLabel: LocalizationStrings.everyStringLocalized,
        ),
      if (metrics != null)
        RepeatedStringsSection(
          projectPath: projectRoot.path,
          metrics: metrics,
          arbTemplate: state.arbFileOf(state.templateLocale),
        ),
    ];
    if (sections.isEmpty) return statusView;
    final isComplete = state.status == LocalizationStatus.complete;
    // The sections above the splitter, the keys, or the setup still to
    // do, below it, heading their pane
    return SplitPanes(
      id: _splitId,
      panes: [
        SplitPane(_sectionsPaneId, PanelScrollView(children: sections)),
        SplitPane.section(
          LocalizationStrings.keys,
          SectionPanel(
            title: isComplete ? LocalizationStrings.keys : AppStrings.setup,
            count: isComplete ? state.comparisons.length : null,
            isScrollable: true,
            child: statusView,
          ),
        ),
      ],
    );
  }

  /// The project's locales, the template's kept, the others removable,
  /// with a menu adding more.
  Widget _localesSection(LocalizationState state) {
    final locales = state.locales;
    return SectionPanel(
      title: LocalizationStrings.locales,
      isExpanded: true,
      count: locales.length,
      child: LocaleBadges(
        locales: locales,
        defaultLocale: state.templateLocale,
        onAdd: _addLocale,
        onRemove: _removeLocale,
      ),
    );
  }

  /// The view for [state]'s status.
  Widget _buildStatusContent(LocalizationState state) {
    switch (state.status) {
      case LocalizationStatus.checking:
        // The ring around the tab header's RefreshButton shows the check
        return const EmptyState(
          message: LocalizationStrings.checkingLocalization,
        );
      case LocalizationStatus.noProject:
        return const NoProjectPlaceholder();
      case LocalizationStatus.notFlutterProject:
        return const EmptyState(
          icon: Icons.flutter_dash,
          title: LocalizationStrings.notAFlutterProjectTitle,
          message: LocalizationStrings.notAFlutterProjectMessage,
        );
      case LocalizationStatus.notStarted:
        return LocalizationSetupWidget(
          onInitializeLocalization: _initializeLocalization,
        );
      case LocalizationStatus.partial:
        return _buildPartialView(state);
      case LocalizationStatus.complete:
        return _buildCompleteView(state);
      case LocalizationStatus.error:
        // The tab header's RefreshButton checks again
        return const EmptyState.error(
          message: LocalizationStrings.localizationCheckFailed,
        );
    }
  }

  /// The checklist and next step for a partly set up project.
  Widget _buildPartialView(LocalizationState state) {
    final checks = state.checks;
    if (checks == null) {
      return const EmptyState(
        message: LocalizationStrings.checkingLocalization,
      );
    }
    final hasArbFiles = checks.hasArbFiles;
    final hasValidArbFiles = state.arbFiles.isNotEmpty;
    final hasGeneratedClasses = checks.hasGeneratedClasses;
    final hasAppIntegration = checks.hasAppIntegration;

    final hasEntries = state.arbFiles.isNotEmpty;
    final entry = _entryBuilder(state);
    return _entryList(
      hasEntries ? state.comparisons : const [],
      entry: entry,
      header: [
        const SectionTitle(LocalizationStrings.localizationPartiallySetUp),
        Text(
          LocalizationStrings.localizationPartialIntro,
          style: AppTextStyle.body,
        ),
        const BulletList(AppStrings.localizationComponents),
        Text(LocalizationStrings.currentStatus, style: AppTextStyle.body),

        // Status checks
        _buildStatusCheck(
          LocalizationStrings.localizationDependenciesConfigured,
          checks.hasDependencies,
        ),
        _buildStatusCheck(
          LocalizationStrings.generateFlagConfigured,
          checks.hasGenerateFlag,
        ),
        _buildStatusCheck(LocalizationStrings.arbFilesExist, hasArbFiles),
        if (hasArbFiles) ...[
          hasValidArbFiles
              ? _buildStatusCheck(LocalizationStrings.arbValid, true)
              : _buildStatusCheckWithMalformedFiles(
                  LocalizationStrings.arbValid,
                  state.malformedArbFiles,
                ),
        ],
        _buildStatusCheck(
          LocalizationStrings.generatedClassesExist,
          hasGeneratedClasses,
        ),
        _buildStatusCheck(
          LocalizationStrings.appIntegrationComplete,
          hasAppIntegration,
        ),

        // Next Steps section
        const SectionTitle(LocalizationStrings.nextSteps),

        // Show specific actions based on what's missing
        if (!hasArbFiles) ...[
          LocalizationSetupWidget.initializeCard(_initializeLocalization),
        ] else if (!hasValidArbFiles) ...[
          // Only the user can tell what the files should hold
          ActionCard(
            title: LocalizationStrings.malformedArbFiles,
            icon: StatusTone.warning.icon,
            description: LocalizationStrings.malformedArbFilesDescription,
          ),
        ] else if (!hasGeneratedClasses) ...[
          ActionCard.fix(
            title: LocalizationStrings.generateLocalizationClasses,
            description: LocalizationStrings.generateLocalizationDescription,
            label: LocalizationStrings.generate,
            onPressed: _generateLocalizationClasses,
          ),
        ] else if (!hasAppIntegration) ...[
          ActionCard.fix(
            title: LocalizationStrings.wireTheApp,
            description: LocalizationStrings.wireTheAppDescription,
            label: LocalizationStrings.wireApp,
            onPressed: _wireApp,
          ),
        ],

        // ARB file management, its entries following, if files are loaded
        if (hasEntries)
          const SectionTitle(LocalizationStrings.arbFileManagement),
      ],
    );
  }

  /// [comparisons] as entries built by [entry], one section gap apart and
  /// built as they scroll into view, however many keys the project has.
  /// With a [header], its sections come first and the whole list is laid
  /// out as a panel's sections, inset; without, it fills its pane with no
  /// inset, as a pane's content.
  Widget _entryList(
    List<ArbComparison> comparisons, {
    required Widget Function(ArbComparison comparison) entry,
    List<Widget>? header,
  }) => PanelScrollView.builder(
    inDialog: header == null,
    sections: [
      for (final section in header ?? const <Widget>[]) [(_) => section],
      for (final comparison in comparisons) [(_) => entry(comparison)],
    ],
  );

  /// The filterable list of every ARB key, flagging duplicated English
  /// values.
  Widget _buildCompleteView(LocalizationState state) {
    final filteredComparisons = state.comparisons
        .where((comparison) => comparison.matches(_filterQuery))
        .toList();
    final duplicatedValues = ref.watch(arbRepeatsProvider).keys.toSet();
    // Repeated Strings lists the duplicated values; each entry is flagged
    final entry = _entryBuilder(state, duplicatedValues: duplicatedValues);

    return Column(
      children: [
        Expanded(
          child: state.arbFiles.isEmpty
              ? const EmptyState(message: LocalizationStrings.noArbFilesFound)
              : _entryList(filteredComparisons, entry: entry),
        ),
        // Filter bar
        FilterField(
          controller: _filterController,
          hintText: LocalizationStrings.filterLocalizationKeys,
        ),
      ],
    );
  }

  /// Builds the entry of each key of [state], with fCheck's untranslated
  /// locales, read now as list items build after this panel, and a
  /// Translate button for each; one whose template value is among
  /// [duplicatedValues] is flagged.
  Widget Function(ArbComparison comparison) _entryBuilder(
    LocalizationState state, {
    Set<String> duplicatedValues = const {},
  }) {
    final untranslated = ref.watch(untranslatedLocalesProvider);
    return (comparison) => LocalizationEntryWidget(
      comparison: comparison,
      templateLocale: state.templateLocale,
      untranslated: untranslated == null
          ? null
          : untranslated[comparison.key] ?? const {},
      showWarning: duplicatedValues.contains(comparison.englishValue),
      onTranslate: (locale) {
        if (_controller.translationOf(comparison, locale)
            case final translation?) {
          ref.read(quickFixControllerProvider).translate([
            translation,
          ], notify: QuickFixReporter(context).notify);
        }
      },
    );
  }

  /// Handles `_buildStatusCheck`.
  Widget _buildStatusCheck(String label, bool isComplete) {
    return StatusIndicator.tone(
      isComplete ? StatusTone.success : StatusTone.warning,
      label: label,
    );
  }

  /// The check [label] failed, then a row per file of [malformedFiles],
  /// each opening it.
  Widget _buildStatusCheckWithMalformedFiles(
    String label,
    List<String> malformedFiles,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatusIndicator.tone(StatusTone.error, label: label),
        const SizedBox(height: AppSpacing.tiny),
        RowTextIndent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                LocalizationStrings.arbFilesWithInvalidJson,
                style: StatusTone.error.toned(context),
              ),
              const SizedBox(height: AppSpacing.tiny),
              for (final filePath in malformedFiles)
                TreeRow.filePath(
                  filePath,
                  onTap: () => openFile(ref.read, filePath),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
