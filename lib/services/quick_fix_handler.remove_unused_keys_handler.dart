part of 'quick_fix_handler.dart';

/// Runs [QuickFix.removeUnusedKeys] once the user confirms the keys.
class RemoveUnusedKeysHandler implements QuickFixHandler {
  /// Creates the handler removing keys through [_remover].
  const RemoveUnusedKeysHandler(this._remover);

  final ArbKeyRemover _remover;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    final keys = ArbKeyRemover.unusedKeys(await request.metrics());
    if (keys.isEmpty) return _nothingToDo(QualityStrings.noUnusedKeys);
    if (!await request.confirm(
      QualityStrings.keysKeysCountNotUsedByThe(
        keys.join(', '),
        keys.length.choose(AppStrings.isVerb, AppStrings.areVerb),
      ),
    )) {
      return null;
    }
    final result = await _remover.apply(request.projectPath, keys);
    return (summary: result.summary, changedFiles: result.changedFiles);
  }
}
