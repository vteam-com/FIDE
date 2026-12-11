import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/analyzer_review.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/view_dialog_review.dart';
import 'package:fide/panels/right/analyzer_findings_list.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/action_card.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The Dialogs in Views review of the project at [projectPath]: each
/// dialog a view builds itself, with what it builds and where, a click
/// away in the editor beside the review, with Extract Dialog, which moves
/// it into its own widget in the dialogs folder, named by the user.
class ViewDialogList extends AnalyzerFindingsList<CodeCategory, ViewDialog> {
  /// Creates the list of [review]'s dialogs.
  const ViewDialogList({
    super.key,
    required super.projectPath,
    required this.review,
  });

  /// The review shown.
  final ViewDialogReview review;

  /// [dialog]'s card: the view's file, what the call builds, Extract
  /// Dialog or why code can't extract it, and the row opening it in the
  /// editor; disabled while a change is [running].
  @override
  Widget card(
    BuildContext context,
    WidgetRef ref,
    ViewDialog dialog, {
    required Object? running,
  }) {
    final fix = dialog.fix;
    return ActionCard(
      icon: AnalyzerReview.dialogs.icon,
      title: p.posix.basename(dialog.path),
      description: dialog.summary,
      action: fix == null
          ? null
          : PrimaryButton(
              icon: AppIcon.fix,
              label: fix.label,
              onPressed: running != null
                  ? null
                  : () => runFix(
                      context,
                      ref,
                      fix,
                      title: AppStrings.extractDialog,
                      nameLabel: 'Dialog name',
                      takenNames: review.takenNames,
                      layers: review.graph,
                      packageName: review.packageName,
                    ),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.medium,
        children: [
          if (dialog.noFix case final why?)
            Text(why, style: AppTextStyle.secondary(context)),
          FileLocationRow(
            name: dialog.owner ?? p.posix.basename(dialog.path),
            path: ProjectPaths(projectPath).absoluteOf(dialog.path),
            line: dialog.line,
            rootPath: projectPath,
          ),
        ],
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
  String labelOf(CodeCategory kind) => kind.label;

  /// None: each dialog is extracted on its own, as it is named.
  @override
  Widget? sectionAction(
    BuildContext context,
    WidgetRef ref,
    CodeCategory kind,
    List<ViewDialog> findings, {
    required Object? running,
  }) => null;
}
