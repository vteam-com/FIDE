part of 'quick_fix_handler.dart';

/// Runs [QuickFix.fixContrast]: writes the fixes a fresh color contrast
/// analysis found for the colors below WCAG 2 level AA.
class FixContrastHandler implements QuickFixHandler {
  /// Creates the handler analyzing with [_analyzer] and writing through
  /// the fixer [_fixer] reads, null while no project is open.
  const FixContrastHandler(this._analyzer, this._fixer);

  final ColorContrastAnalyzer _analyzer;

  final ColorContrastFixer? Function() _fixer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final fixer = _fixer();
    if (fixer == null) return _nothingToDo(AppStrings.noProjectIsOpen);
    final analyzer = _analyzer;
    final projectPath = request.projectPath;
    final report = await Isolate.run(() => analyzer.analyze(projectPath));
    final fixable = [
      for (final finding in report.findings)
        if (finding.canFix) finding,
    ];
    if (fixable.isEmpty) return _nothingToDo(QualityStrings.noColorCodeCanFix);
    final changed = await fixer.apply(fixable);
    request.onFilesDone?.call(changed, succeeded: true);
    return (
      summary: QualityStrings.fixedColorsInFiles(
        fixable.length.count(AppStrings.colorNoun),
        changed.length.count(AppStrings.fileNoun),
      ),
      changedFiles: changed,
    );
  }
}
