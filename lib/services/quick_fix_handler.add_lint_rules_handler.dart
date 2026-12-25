part of 'quick_fix_handler.dart';

/// Runs [QuickFix.addLintRules]: turns on the recommended lint rules, as
/// the maintenance service does, then applies what `dart fix` fixes of
/// what they report through the [AnalyzerFixer] behind
/// [QuickFix.applyDartFixes], completed and checked.
class AddLintRulesHandler implements QuickFixHandler {
  /// Creates the handler turning the rules on with [_add], then fixing
  /// with [_fixer].
  const AddLintRulesHandler(this._add, this._fixer);

  /// Turns on the rules of the project at a path, returning the package
  /// whose rules it included, null when the project lints already.
  final Future<String?> Function(String projectPath) _add;

  final AnalyzerFixer _fixer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final projectPath = request.projectPath;
    request.onProgress?.call(QualityStrings.addingLintRules);
    final package = await _add(projectPath);
    if (package == null) {
      return _nothingToDo(QualityStrings.projectLintsAlready);
    }
    final (changedFiles: fixed, before: _, after: _) = await _fixer.fix(
      projectPath,
      select: QuickFix.unclaimedAmong,
      tidy: QuickFix.removeUnusedImports.dartCodes,
      cancel: request.cancel,
      onProgress: request.onProgress,
    );
    if (fixed.isNotEmpty) request.onFilesDone?.call(fixed, succeeded: true);
    final paths = ProjectPaths(projectPath);
    return (
      summary: [
        QualityStrings.addedPackage(package),
        if (fixed.isNotEmpty)
          QualityStrings.dartFixFixedFiles(
            fixed.length.count(AppStrings.fileNoun),
          ),
      ].join(AppStrings.factSeparator),
      changedFiles: {
        paths.analysisOptions,
        paths.pubspec,
        paths.pubspecLock,
        ...fixed,
      }.toList(),
    );
  }
}
