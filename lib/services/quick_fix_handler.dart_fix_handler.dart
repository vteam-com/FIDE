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
    final codes = _fix.dartCodes;
    // No code is every code to `dart fix`: never run it so
    if (codes.isEmpty) return _nothingToDo(QualityStrings.nothingLeftToFix);
    final changed = await _fixer.apply(request.projectPath, codes);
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

/// The codes `dart fix`, run by [fixer], can fix in the project at
/// [projectPath] now, read from a dry run, less those a fix of their own
/// claims ([QuickFix.unclaimedAmong]); throws when the dry run fails.
Future<Set<String>> _unclaimedFixableCodes(
  DartFixer fixer,
  String projectPath,
) async {
  final fixable = await fixer.fixableCodes(projectPath);
  if (fixable == null) throw Exception(QualityStrings.dartFixDryRunFailed);
  return QuickFix.unclaimedAmong(fixable);
}
