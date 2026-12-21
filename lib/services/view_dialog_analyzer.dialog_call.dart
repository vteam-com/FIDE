part of 'view_dialog_analyzer.dart';

/// A dialog a view builds itself, as found, with Extract Dialog's plan,
/// its name left to propose once every name the views see is known.
class _DialogCall {
  /// Creates the [found] dialog, which [plan] extracts.
  const _DialogCall(this.found, this.plan);

  /// The dialog as found, offering no fix yet.
  final ViewDialog found;

  /// What extracting the dialog takes, or why code can't.
  final _Plan plan;

  /// The dialog as the review lists it, Extract Dialog proposing a name
  /// none of [taken].
  ViewDialog reviewed(Set<String> taken) {
    final draft = plan.draft;
    return found.withFix(
      noFix: plan.noFix,
      fix: draft == null
          ? null
          : SourceFix(
              AnalyzerStrings.extractDialog,
              draft.edits,
              created: draft.created,
              nameHint: uniqueName(draft.nameBase, taken.contains),
              done: AnalyzerStrings.extractedWidgetName(SourceFix.widgetName),
            ),
    );
  }
}
