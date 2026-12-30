import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/lazy_row_reveal.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'analyzer_findings_list.findings_view.dart';
part 'analyzer_findings_list.shelved_findings.dart';

/// A review of the Analyzer tab for the project at [projectPath], listed
/// as a section per kind of finding that has any: its title, the kind's
/// [labelOf] with how many findings it can change and its
/// [sectionAction], what the kind is about, then the [card] of each
/// finding it can change; those it can't ([isActionable]) fold last
/// under one closed row, [shelvedLabel], as nothing there waits on the
/// user; [emptyMessage] when there are none.
///
/// Its changes run through [analyzerFixControllerProvider], one at a
/// time: the builders get the key of the one running, null while none
/// is, to disable their buttons; the app is blocked meanwhile by the
/// dialog showing it.
///
/// A file asked for through [analyzerRevealPathProvider] has the card of
/// its first finding scrolled into view.
abstract class AnalyzerFindingsList<K, T> extends ConsumerWidget {
  /// Creates the list of a review of the project at [projectPath].
  const AnalyzerFindingsList({super.key, required this.projectPath});

  /// The open project's folder.
  final String projectPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(analyzerFixControllerProvider);
    final revealed = ref.watch(analyzerRevealPathProvider);
    final revealedPath = revealed == null
        ? null
        : ProjectPaths(projectPath).relativeOf(revealed);
    final sections = [
      for (final kind in kinds)
        if (findingsOf(kind) case final findings when findings.isNotEmpty)
          (kind, findings),
    ];
    if (sections.isEmpty) {
      return EmptyState(icon: StatusTone.success.icon, message: emptyMessage);
    }
    // Each row built as it scrolls into view, the first card in the file
    // asked for revealed
    final rows = <WidgetBuilder>[];
    int? revealRow;
    for (final (kind, findings) in sections) {
      final actionable = findings.where(isActionable).toList();
      final shelved = [
        for (final finding in findings)
          if (!isActionable(finding)) finding,
      ];
      rows
        ..add(
          (_ /*context*/) => SectionTitle(
            labelOf(kind),
            count: actionable.length,
            action: sectionAction(
              context,
              ref,
              kind,
              findings,
              running: running,
            ),
          ),
        )
        ..add(
          (context) =>
              Text(describe(kind), style: AppTextStyle.secondary(context)),
        );
      for (final finding in actionable) {
        if (revealRow == null && _isIn(finding, revealedPath)) {
          revealRow = rows.length;
        }
        rows.add(
          (_ /*context*/) => card(context, ref, finding, running: running),
        );
      }
      if (shelved.isEmpty) continue;
      if (revealRow == null && shelved.any((f) => _isIn(f, revealedPath))) {
        revealRow = rows.length;
      }
      rows.add(
        (_ /*context*/) => _ShelvedFindings(
          label: shelvedLabel(shelved.length),
          cards: () => [
            for (final finding in shelved)
              card(context, ref, finding, running: running),
          ],
        ),
      );
    }
    return _FindingsView(rows: rows, revealed: revealed, revealRow: revealRow);
  }

  /// Whether [finding] is in the file at [path], project-relative; false
  /// without one.
  bool _isIn(T finding, String? path) =>
      path != null && pathsOf(finding).contains(path);

  /// Whether the user can act on [finding] here, a change being offered;
  /// those it can't are neither counted nor listed among the others.
  bool isActionable(T _ /*finding*/) => true;

  /// The name of the row folding the [count] findings of a section that
  /// aren't [isActionable].
  String shelvedLabel(int count) => AnalyzerStrings.findingsWithNoChangeOffered(
    count.count(AppStrings.findingNoun),
  );

  /// The card of [finding], with its changes, disabled while one is
  /// [running].
  Widget card(
    BuildContext context,
    WidgetRef ref,
    T finding, {
    required Object? running,
  });

  /// The row of [place], its path project-relative, called [name], opening
  /// it in the editor beside the review: a card's place in the code, with
  /// [icon] and [note] as [FileLocationRow] shows them.
  Widget placeRow(
    SourceLocation place, {
    required String name,
    IconData? icon,
    String? note,
  }) => FileLocationRow(
    name: name,
    path: ProjectPaths(projectPath).absoluteOf(place.path),
    line: place.line,
    rootPath: projectPath,
    icon: icon,
    note: note,
  );

  /// Makes [fix]'s edits, after asking the name of the widget it extracts
  /// when it does, in a prompt titled [title] with its field labeled
  /// [nameLabel] (a class name none of [takenNames]), the app blocked
  /// meanwhile, then shows how it went in its dialog. No fix adds a Layers issue to
  /// [layers], the project's in the package [packageName]; [key] names
  /// the button that started it, [fix] when null.
  Future<void> runFix(
    BuildContext context,
    WidgetRef ref,
    SourceFix fix, {
    required String title,
    required String nameLabel,
    required Set<String> takenNames,
    required ImportGraph layers,
    required String? packageName,
    Object? key,
  }) async {
    var named = fix;
    if (fix.nameHint case final hint?) {
      final name = await MessageBox.promptForText(
        context,
        title: title,
        labelText: nameLabel,
        hintText: hint,
        initialText: hint,
        confirmLabel: AnalyzerStrings.extract,
      );
      if (name == null || name.isEmpty || !context.mounted) return;
      if (SourceFix.nameError(name, takenNames) case final error?) {
        MessageBox.showError(context, error);
        return;
      }
      named = fix.named(name);
    }
    await BlockingTaskDialog.runToOutcome(
      context,
      title: fix.label,
      step: AnalyzerStrings.rewritingFiles(
        fix.paths.length.count(AppStrings.fileNoun),
      ),
      run: (task) => ref
          .read(analyzerFixControllerProvider.notifier)
          .fix(
            projectPath,
            named,
            key: key ?? fix,
            layers: layers,
            packageName: packageName,
            task: task,
          ),
    );
  }

  /// The project-relative paths of the files [finding] is in, with `/`
  /// separators.
  Iterable<String> pathsOf(T finding);

  /// What findings of [kind] are about.
  String describe(K kind);

  /// Shown when no kind has a finding.
  String get emptyMessage;

  /// The findings of [kind], in order.
  List<T> findingsOf(K kind);

  /// The kinds of findings, in display order.
  List<K> get kinds;

  /// The name of [kind], heading its section.
  String labelOf(K kind);

  /// The change applying to all [findings] of [kind], at the end of their
  /// section's heading, disabled while one is [running]; null when none
  /// does.
  Widget? sectionAction(
    BuildContext context,
    WidgetRef ref,
    K kind,
    List<T> findings, {
    required Object? running,
  });
}
