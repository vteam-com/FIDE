import 'package:fide/models/code_category.dart';

part 'view_dialog_review.view_dialog.dart';

/// What the Analyzer tab's Dialogs in Views review shows for a project:
/// the dialogs its views build themselves, read once off the UI thread.
///
/// Evaluation: FIDE finds these itself for now; once they prove useful,
/// the analysis moves into fCheck.
class ViewDialogReview {
  /// Creates the review of [viewCount] view files.
  const ViewDialogReview({required this.dialogs, required this.viewCount});

  /// The dialogs built in a view, by file then line.
  final List<ViewDialog> dialogs;

  /// How many view files were read.
  final int viewCount;

  /// What the review is about, and where such a dialog belongs.
  static String get description =>
      'A dialog built inside a view belongs in its own widget in '
      '${CodeCategory.dialogs.directories.first}, so the view only opens '
      'it.';

  /// The dialogs as Markdown, to share with a team or another AI: what
  /// the review is about, then each dialog with where it is built.
  String get markdown => [
    '# Dialogs in Views',
    '${dialogs.length} dialogs built in $viewCount views',
    description,
    [for (final dialog in dialogs) dialog.markdown].join('\n'),
  ].join('\n\n');
}
