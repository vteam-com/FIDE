import 'package:fide/models/analyzer_review.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/panels/right/analyzer_findings_list.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The Dialogs in Views review of the project at [projectPath]: each
/// dialog a view builds itself, with what it builds and where, a click
/// away in the editor beside the review, so the user moves it into its
/// own widget in the dialogs folder.
class ViewDialogList extends AnalyzerFindingsList<CodeCategory, ViewDialog> {
  /// Creates the list of [review]'s dialogs.
  const ViewDialogList({
    super.key,
    required super.projectPath,
    required this.review,
  });

  /// The review shown.
  final ViewDialogReview review;

  /// [dialog]'s card: the view's file, what the call builds, and the row
  /// opening it in the editor.
  @override
  Widget card(
    BuildContext context,
    WidgetRef ref,
    ViewDialog dialog, {
    required Object? running,
  }) {
    return ActionCard(
      icon: AnalyzerReview.dialogs.icon,
      title: p.posix.basename(dialog.path),
      description: dialog.summary,
      child: FileLocationRow(
        name: dialog.owner ?? p.posix.basename(dialog.path),
        path: ProjectPaths(projectPath).absoluteOf(dialog.path),
        line: dialog.line,
        rootPath: projectPath,
      ),
    );
  }

  @override
  String describe(CodeCategory kind) => ViewDialogReview.description;

  @override
  String get emptyMessage => 'No view builds a dialog';

  @override
  List<ViewDialog> findingsOf(CodeCategory kind) => review.dialogs;

  @override
  List<CodeCategory> get kinds => const [CodeCategory.dialogs];

  @override
  Iterable<String> pathsOf(ViewDialog finding) => [finding.path];

  @override
  Widget sectionTitle(
    BuildContext context,
    WidgetRef ref,
    CodeCategory kind,
    List<ViewDialog> findings, {
    required Object? running,
  }) => SectionTitle('${kind.label} (${findings.length})');
}
