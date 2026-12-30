part of 'quick_fix_handler.dart';

/// Runs [QuickFix.fixCompileErrors] through [CompileErrorFixer].
class FixCompileErrorsHandler implements QuickFixHandler {
  /// Creates the handler fixing with [_fixer].
  const FixCompileErrorsHandler(this._fixer);

  final CompileErrorFixer _fixer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final result = await _fixer.fix(
      request.projectPath,
      cancel: request.cancel,
      onProgress: request.onProgress,
    );
    final left = result.left.length.count(AppStrings.errorNoun);
    if (!result.fixedSome) {
      return _nothingToDo(
        result.left.isEmpty
            ? QualityStrings.nothingLeftToFix
            : QualityStrings.noSureFix(left),
      );
    }
    request.onFilesDone?.call(result.changedFiles, succeeded: true);
    return (
      summary: [
        QualityStrings.fixLabelFixedFiles(
          QuickFix.fixCompileErrors.label,
          result.changedFiles.length.count(AppStrings.fileNoun),
        ),
        if (result.left.isNotEmpty) QualityStrings.issuesLeft(left),
      ].join(AppStrings.factSeparator),
      changedFiles: result.changedFiles,
    );
  }
}
