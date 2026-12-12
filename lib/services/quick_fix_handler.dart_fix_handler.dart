part of 'quick_fix_handler.dart';

/// Runs a [QuickFix] that `dart fix` applies, such as
/// [QuickFix.specifyTypes] or [QuickFix.removeUnusedImports], for the fix's [QuickFix.dartCodes] alone.
class DartFixHandler implements QuickFixHandler {
  /// Creates the handler applying [_fix] through [_fixer].
  const DartFixHandler(this._fixer, this._fix);

  final QuickFix _fix;

  final DartFixer _fixer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final changed = await _fixer.apply(request.projectPath, _fix.dartCodes);
    if (changed.isEmpty) return _nothingToDo('Nothing left to fix');
    request.onFilesDone?.call(changed, succeeded: true);
    return (
      summary:
          '${_fix.label}: fixed ${changed.length.count(AppStrings.fileNoun)}',
      changedFiles: changed,
    );
  }
}
