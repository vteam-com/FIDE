part of 'quick_fix_handler.dart';

/// Runs [QuickFix.fixContrast]: writes the fixes a fresh color contrast
/// analysis found for the colors below WCAG 2 level AA, once each, checked
/// to compile.
class FixContrastHandler implements QuickFixHandler {
  /// Creates the handler analyzing with [_analyzer] and writing through
  /// the writer [_writer] reads, null while no project is open.
  const FixContrastHandler(this._analyzer, this._writer);

  final ColorContrastAnalyzer _analyzer;

  final SourceWriter? Function() _writer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final writer = _writer();
    if (writer == null) return _nothingToDo(AppStrings.noProjectIsOpen);
    final analyzer = _analyzer;
    final projectPath = request.projectPath;
    final report = await Isolate.run(() => analyzer.analyze(projectPath));
    final fixable = [
      for (final finding in report.findings)
        if (finding.canFix) finding,
    ];
    if (fixable.isEmpty) return _nothingToDo(QualityStrings.noColorCodeCanFix);
    final changed = await writer.writeFix(
      projectPath,
      SourceFix(QualityStrings.fixContrast, [
        for (final finding in fixable) ...finding.fix,
      ]),
      QualityStrings.fixingColorContrast,
    );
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
