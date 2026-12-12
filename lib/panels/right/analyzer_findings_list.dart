import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A review of the Analyzer tab for the project at [projectPath], listed
/// as a section per kind of finding that has any: its title, the kind's
/// [labelOf] with how many findings it has and its [sectionAction], what
/// the kind is about, then each finding's [card]; [emptyMessage] when
/// there are none.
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
    final revealedKey = GlobalKey();
    var isRevealedShown = false;
    if (revealed != null) {
      WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
        if (!context.mounted) return;
        if (ref.read(analyzerRevealPathProvider) == revealed) {
          ref.read(analyzerRevealPathProvider.notifier).set(null);
        }
        if (revealedKey.currentContext case final shown?) {
          Scrollable.ensureVisible(shown, duration: AppDuration.editorScroll);
        }
      });
    }
    Widget cardShown(T finding) {
      final built = card(context, ref, finding, running: running);
      if (isRevealedShown ||
          revealedPath == null ||
          !pathsOf(finding).contains(revealedPath)) {
        return built;
      }
      isRevealedShown = true;
      return KeyedSubtree(key: revealedKey, child: built);
    }

    final sections = [
      for (final kind in kinds)
        if (findingsOf(kind) case final findings when findings.isNotEmpty)
          (kind, findings),
    ];
    if (sections.isEmpty) {
      return EmptyState(
        icon: Icons.check_circle_outline,
        message: emptyMessage,
      );
    }
    return PanelScrollView(
      children: [
        for (final (kind, findings) in sections) ...[
          SectionTitle(
            labelOf(kind),
            count: findings.length,
            action: sectionAction(
              context,
              ref,
              kind,
              findings,
              running: running,
            ),
          ),
          Text(describe(kind), style: AppTextStyle.secondary(context)),
          for (final finding in findings) cardShown(finding),
        ],
      ],
    );
  }

  /// The card of [finding], with its changes, disabled while one is
  /// [running].
  Widget card(
    BuildContext context,
    WidgetRef ref,
    T finding, {
    required Object? running,
  });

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
        confirmLabel: 'Extract',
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
      step: 'Rewriting ${fix.paths.length.count(AppStrings.fileNoun)}…',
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
