part of 'quick_fix_handler.dart';

/// Runs [QuickFix.removeDeadCode] once the user confirms what goes: the
/// dead code fCheck finds and the dead code `dart analyze` reports.
class RemoveDeadCodeHandler implements QuickFixHandler {
  /// Creates the handler removing through the remover [_remover] reads,
  /// the analyzer's findings read on the code resolved by the runner
  /// [_runner] reads, each null while no project is open.
  const RemoveDeadCodeHandler(this._remover, this._runner);

  final DeadCodeRemover? Function() _remover;

  final ResolvedCodeRunner? Function() _runner;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    final remover = _remover();
    final runner = _runner();
    if (remover == null || runner == null) {
      return _nothingToDo(AppStrings.noProjectIsOpen);
    }
    final projectPath = request.projectPath;
    final unused = await runner.runResolved(
      (units) => UnusedCodeFinder.findIn(units, projectPath),
    );
    final plan = request.analyzerOnly
        ? await DeadCodeRemover.planUnused(projectPath, unused)
        : await DeadCodeRemover.plan(
            projectPath,
            await request.metrics(),
            unused: unused,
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
