part of 'quick_fix_handler.dart';

/// Runs a [QuickFix] that `dart fix` applies, such as
/// [QuickFix.specifyTypes] or [QuickFix.removeUnusedImports], for the
/// fix's [QuickFix.dartCodes] alone, or [QuickFix.applyDartFixes], for the
/// codes `dart fix` can fix now that no other fix claims.
class DartFixHandler implements QuickFixHandler {
  /// Creates the handler applying [_fix] through [_fixer].
  const DartFixHandler(this._fixer, this._fix);

  final QuickFix _fix;

  final DartFixer _fixer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final codes = await _codesFor(request.projectPath);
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

  /// The codes the fix applies `dart fix` for in the project at
  /// [projectPath]: its own, or, for [QuickFix.applyDartFixes], those a
  /// dry run proposes fixes for that no other fix claims.
  Future<Set<String>> _codesFor(String projectPath) async {
    if (_fix != QuickFix.applyDartFixes) return _fix.dartCodes;
    return _unclaimedFixableCodes(_fixer, projectPath);
  }
}

/// The codes `dart fix`, run by [fixer], can fix in the project at
/// [projectPath] now, read from a dry run, less those a fix of their own
/// claims ([QuickFix.claimedDartCodes]); throws when the dry run fails.
Future<Set<String>> _unclaimedFixableCodes(
  DartFixer fixer,
  String projectPath,
) async {
  final fixable = await fixer.fixableCodes(projectPath);
  if (fixable == null) throw Exception(QualityStrings.dartFixDryRunFailed);
  return fixable.difference(QuickFix.claimedDartCodes);
}
