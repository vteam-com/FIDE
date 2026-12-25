part of 'quick_fix_handler.dart';

/// Runs a [QuickFix] that `dart fix` applies for the fix's
/// [QuickFix.dartCodes] alone, such as [QuickFix.specifyTypes] or
/// [QuickFix.removeUnusedImports]; [ApplyDartFixesHandler] runs
/// [QuickFix.applyDartFixes].
class DartFixHandler implements QuickFixHandler {
  /// Creates the handler applying [_fix] through [_fixer].
  const DartFixHandler(this._fixer, this._fix);

  final QuickFix _fix;

  final DartFixer _fixer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final changed = await _fixer.apply(request.projectPath, _fix.dartCodes);
    if (changed.isEmpty) return _nothingToDo(QualityStrings.nothingLeftToFix);
    request.onFilesDone?.call(changed, succeeded: true);
    return (
      summary: QualityStrings.fixLabelFixedFiles(
        _fix.label,
        changed.length.count(AppStrings.fileNoun),
      ),
      changedFiles: changed,
    );
  }
}
