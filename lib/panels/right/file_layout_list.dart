import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/file_layout_review.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/panels/right/analyzer_findings_list.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/code_category_icon.dart';
import 'package:fide/widgets/fix_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The File Layout review of the project at [projectPath]: for each kind
/// of file (views, widgets, models) which folder it belongs in, then each
/// file outside it, a click away in the editor, with Move, which moves it
/// there with its parts and points every import naming it at its new
/// place; Move All on a kind with several to move. No move adds a
/// Layers issue, as fCheck judges the project's dependencies: a move
/// takes along the files that would otherwise add one, and says which it
/// fixes; a file that can't move says why.
class FileLayoutList extends AnalyzerFindingsList<CodeCategory, FileMove> {
  /// Creates the list of [review]'s moves.
  const FileLayoutList({
    super.key,
    required super.projectPath,
    required this.review,
  });

  /// Fewest files a kind has to move for its section to offer Move All.
  static const int minMoveAll = 2;

  /// The review shown.
  final FileLayoutReview review;

  /// [move]'s card: the file, the folder it moves from and to, with its
  /// parts, the files moved along and the Layers issues it fixes, and
  /// Move, or
  /// why it can't move; disabled while a change is [running].
  @override
  Widget card(
    BuildContext context,
    WidgetRef ref,
    FileMove move, {
    required Object? running,
  }) {
    final blocker =
        move.blocker ??
        switch (move.addedIssue) {
          final issue? => AnalyzerStrings.movingItWouldAddALayers(issue),
          null => null,
        };
    final along = move.along;
    return ActionCard.finding(
      icon: move.category.icon,
      title: p.posix.basename(move.path),
      description: AnalyzerStrings.fromMovePathToTargetValue(
        p.posix.dirname(move.path),
        p.posix.dirname(move.target),
        move.parts.isEmpty
            ? ''
            : AnalyzerStrings.withParts(
                move.parts.length.count(AppStrings.partNoun),
              ),
      ),
      fixes: [
        if (blocker == null)
          FixAction(
            AppStrings.move,
            () => _move(
              context,
              ref,
              move.planned,
              key: move,
              title: AppStrings.move,
            ),
          ),
      ],
      isRunning: running != null,
      noFix: blocker,
      details: [
        if (along.isNotEmpty)
          Text(
            AnalyzerStrings.movesAlongSoNoLayersIssue(
              along.map((each) => p.posix.basename(each.path)).join(', '),
            ),
            style: AppTextStyle.secondary(context),
          ),
        for (final issue in move.fixedIssues)
          Text(
            AnalyzerStrings.fixesALayersIssueIssue(issue),
            style: AppTextStyle.secondary(context),
          ),
        FileLocationRow(
          name: move.name,
          path: ProjectPaths(projectPath).absoluteOf(move.path),
          line: move.location.line,
          rootPath: projectPath,
        ),
      ],
    );
  }

  @override
  bool isActionable(FileMove finding) => finding.canMove;

  @override
  String shelvedLabel(int count) =>
      AnalyzerStrings.filesFideCantMove(count.count(AppStrings.fileNoun));

  @override
  String describe(CodeCategory kind) => FileLayoutReview.describe(kind);

  @override
  String get emptyMessage => AnalyzerStrings.everyFileIsInIts;

  @override
  Iterable<String> pathsOf(FileMove finding) => [finding.path];

  @override
  List<FileMove> findingsOf(CodeCategory kind) => review.of(kind);

  @override
  List<CodeCategory> get kinds => FileLayoutReview.categories;

  @override
  String labelOf(CodeCategory kind) => kind.label;

  /// Move All, on the section of [findings], the moves of files of
  /// [kind], when several of them can move, which moves as many of them
  /// together as add no Layers issue, with the files they need along;
  /// disabled while a change is [running].
  @override
  Widget? sectionAction(
    BuildContext context,
    WidgetRef ref,
    CodeCategory kind,
    List<FileMove> findings, {
    required Object? running,
  }) {
    final movable = [
      for (final move in findings)
        if (move.canMove) move,
    ];
    if (movable.length < minMoveAll) return null;
    return FixAction(
      AnalyzerStrings.moveAll,
      () => _move(
        context,
        ref,
        review.allPlanOf(kind).moves,
        key: kind,
        title: AnalyzerStrings.moveAll,
      ),
    ).compactButton(isRunning: running != null);
  }

  /// Moves the files of [moves], the app blocked meanwhile by a dialog
  /// titled [title], the button's label, then shows how it went in it; [key]
  /// names the button that started it.
  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    List<FileMove> moves, {
    required Object key,
    required String title,
  }) async {
    await BlockingTaskDialog.runToOutcome(
      context,
      title: title,
      step: AnalyzerStrings.movingFilesAndPointingEveryImport(
        moves.length.count(AppStrings.fileNoun),
        moves.length.choose(AppStrings.itPronoun, AppStrings.themPronoun),
      ),
      run: (task) => ref
          .read(analyzerFixControllerProvider.notifier)
          .move(
            projectPath,
            moves,
            packageName: review.packageName,
            key: key,
            task: task,
          ),
    );
  }
}
