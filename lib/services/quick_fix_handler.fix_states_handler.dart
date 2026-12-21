part of 'quick_fix_handler.dart';

/// Runs [QuickFix.fixStates]: takes the widget `State`s out of place, and
/// the tests reaching into one, from fCheck's findings, then tidies
/// each of their widgets' files with the class splitter, its `State`s
/// only, one file after the other, the tests along. A `State` in another
/// library than its widget, or one that can't be fixed safely, is left as
/// it is, the summary saying why.
class FixStatesHandler implements QuickFixHandler {
  /// Creates the handler tidying the `State`s with [_splitter].
  const FixStatesHandler(this._splitter);

  final ClassSplitWriter _splitter;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    final metrics = await request.metrics();
    final findings = metrics.widgetStateIssues;
    if (findings.isEmpty) {
      return _nothingToDo(QualityStrings.everyStateIsInPlace);
    }
    final widgetFiles = {
      for (final finding in findings)
        if (finding.isFixableByCode)
          metrics.absolutePathOf(finding.widgetFilePath),
    };
    final splits = _SplitRun(_splitter, request);
    splits.skipped.addAll([
      for (final finding in findings)
        if (!finding.isFixableByCode && !finding.isInTest)
          QualityStrings.filePathStateIsInAnotherLibrary(
            p.basename(finding.filePath),
            finding.state,
            finding.widget,
          ),
    ]);
    if (widgetFiles.isNotEmpty &&
        !await request.confirm(
          QualityStrings.fixTheStatesOfWidgetFilesAnd(
            widgetFiles.length.count(QualityStrings.widgetFile),
            QuickFix.fixStates.purpose.capitalized,
          ),
        )) {
      return null;
    }
    await splits.run(
      widgetFiles,
      verb: QualityStrings.fixingTheStatesOf,
      statesOnly: true,
    );
    return splits.outcome(
      splits.results.isEmpty
          ? QualityStrings.fixedNoState
          : splits.results.map((result) => result.summary).join('; '),
    );
  }
}
