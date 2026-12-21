part of 'quick_fix_handler.dart';

/// Runs [QuickFix.removeDeadCode] once the user confirms what goes.
class RemoveDeadCodeHandler implements QuickFixHandler {
  /// Creates the handler removing through the remover [_remover] reads,
  /// null while no project is open.
  const RemoveDeadCodeHandler(this._remover);

  final DeadCodeRemover? Function() _remover;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    final remover = _remover();
    if (remover == null) return _nothingToDo(AppStrings.noProjectIsOpen);
    final plan = await DeadCodeRemover.plan(
      request.projectPath,
      await request.metrics(),
    );
    if (plan.isEmpty) {
      return _nothingToDo(
        plan.kept.isEmpty
            ? QualityStrings.noDeadCode
            : QualityStrings.noDeadCodeCanGoKept(plan.kept.join('; ')),
      );
    }
    final relative = ProjectPaths(request.projectPath).relativeOf;
    if (!await request.confirm(
      [
        if (plan.deleted.isNotEmpty)
          QualityStrings.deletesDeleted(plan.deleted.map(relative).join(', ')),
        if (plan.removed.isNotEmpty)
          QualityStrings.removesRemoved(plan.removed.join(', ')),
        if (plan.kept.isNotEmpty)
          QualityStrings.keepsKept(plan.kept.join('; ')),
      ].join('\n\n'),
    )) {
      return null;
    }
    final changed = await remover.apply(plan);
    return (summary: plan.summary, changedFiles: changed);
  }
}
