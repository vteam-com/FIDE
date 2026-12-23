part of 'quick_fix_handler.dart';

/// Runs [QuickFix.applyDartFixes] with [AnalyzerFixer]: the `dart fix`
/// fixes of the codes no other fix claims, completed and checked, so the
/// project ends with fewer findings and no new error, or as it was.
class ApplyDartFixesHandler implements QuickFixHandler {
  /// Creates the handler fixing with [_fixer].
  const ApplyDartFixesHandler(this._fixer);

  final AnalyzerFixer _fixer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final (:changedFiles, :before, :after) = await _fixer.fix(
      request.projectPath,
      select: QuickFix.unclaimedAmong,
      tidy: QuickFix.removeUnusedImports.dartCodes,
      cancel: request.cancel,
      onProgress: request.onProgress,
    );
    if (changedFiles.isEmpty) {
      return _nothingToDo(QualityStrings.nothingLeftToFix);
    }
    request.onFilesDone?.call(changedFiles, succeeded: true);
    return (
      summary: [
        QualityStrings.fixLabelFixedFiles(
          QuickFix.applyDartFixes.label,
          changedFiles.length.count(AppStrings.fileNoun),
        ),
        QualityStrings.issuesLeft(
          after.diagnostics.length.count(AppStrings.issueNoun),
        ),
      ].join(AppStrings.factSeparator),
      changedFiles: changedFiles,
    );
  }
}
