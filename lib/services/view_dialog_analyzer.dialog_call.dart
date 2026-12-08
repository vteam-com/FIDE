part of 'view_dialog_analyzer.dart';

/// A dialog a view builds itself, as found, with Extract Dialog's plan,
/// its name left to propose once every name the views see is known.
class _DialogCall {
  /// Creates the dialog [shows] opens at [line] of [path].
  const _DialogCall({
    required this.path,
    required this.line,
    required this.shows,
    required this.builds,
    required this.owner,
    required this.plan,
  });

  /// The widget the builder returns; null when code can't tell.
  final String? builds;

  /// The 1-based line of the call.
  final int line;

  /// The class the call is in, a `State` named after its widget.
  final String? owner;

  /// The project-relative path of the view.
  final String path;

  /// What extracting the dialog takes, or why code can't.
  final _Plan plan;

  /// The function opening the dialog.
  final String shows;

  /// The dialog as the review lists it, Extract Dialog proposing a name
  /// none of [taken].
  ViewDialog reviewed(Set<String> taken) {
    final draft = plan.draft;
    return ViewDialog(
      path: path,
      line: line,
      shows: shows,
      builds: builds,
      owner: owner,
      noFix: plan.noFix,
      fix: draft == null
          ? null
          : RepeatedSettingsFix(
              AppStrings.extractDialog,
              draft.edits,
              created: draft.created,
              nameHint: uniqueName(draft.nameBase, taken.contains),
              done: 'Extracted ${RepeatedSettingsFix.widgetName}',
            ),
    );
  }
}
