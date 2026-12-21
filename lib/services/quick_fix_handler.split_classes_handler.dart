part of 'quick_fix_handler.dart';

/// Runs [QuickFix.splitClasses] on each file breaking fCheck's one class
/// per file rule, one after the other, each planned on the files written
/// by the splits before it; a file that can't be split safely is left as
/// it is, the summary saying why.
class SplitClassesHandler implements QuickFixHandler {
  /// Creates the handler making each split with [_splitter].
  const SplitClassesHandler(this._splitter);

  final ClassSplitWriter _splitter;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    final metrics = await request.metrics();
    final paths = [
      for (final file in metrics.fileMetrics)
        if (!file.isOneClassPerFileCompliant) metrics.absolutePathOf(file.path),
    ];
    if (paths.isEmpty) {
      return _nothingToDo(QualityStrings.everyFileHasOnePublic);
    }
    if (!await request.confirm(
      QualityStrings.splitFilesDeclaringMoreThanOne(
        paths.length.count(AppStrings.fileNoun),
        QuickFix.splitClasses.purpose.capitalized,
      ),
    )) {
      return null;
    }
    final splits = _SplitRun(_splitter, request);
    await splits.run(paths, verb: QualityStrings.splitting);
    return splits.outcome(
      QualityStrings.splitFiles(
        splits.results.length.count(AppStrings.fileNoun),
      ),
    );
  }
}
