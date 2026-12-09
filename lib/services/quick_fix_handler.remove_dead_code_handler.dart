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
    if (plan.deleted.isEmpty && plan.edited.isEmpty) {
      return _nothingToDo(
        plan.kept.isEmpty
            ? 'No dead code'
            : 'No dead code can go: ${plan.kept.join('; ')}',
      );
    }
    final relative = ProjectPaths(request.projectPath).relativeOf;
    if (!await request.confirm(
      [
        if (plan.deleted.isNotEmpty)
          'Deletes ${plan.deleted.map(relative).join(', ')}.',
        if (plan.removed.isNotEmpty) 'Removes ${plan.removed.join(', ')}.',
        if (plan.kept.isNotEmpty) 'Keeps ${plan.kept.join('; ')}.',
      ].join('\n\n'),
    )) {
      return null;
    }
    final changed = await remover.apply(plan);
    return (summary: DeadCodeRemover.summaryOf(plan), changedFiles: changed);
  }
}
