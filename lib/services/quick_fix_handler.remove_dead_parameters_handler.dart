part of 'quick_fix_handler.dart';

/// Runs [QuickFix.removeDeadParameters]: removes the dead parameters an
/// analysis of the files as saved now finds, as many functions' as one
/// pass can fix.
class RemoveDeadParametersHandler implements QuickFixHandler {
  /// Creates the handler analyzing with [_analyzer], the code resolved by
  /// the runner [_runner] reads, and writing through the writer [_writer]
  /// reads, each null while no project is open.
  const RemoveDeadParametersHandler(this._analyzer, this._runner, this._writer);

  final DeadParameterAnalyzer _analyzer;

  final ResolvedCodeRunner? Function() _runner;

  final SourceWriter? Function() _writer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final writer = _writer();
    final runner = _runner();
    if (writer == null || runner == null) {
      return _nothingToDo(AppStrings.noProjectIsOpen);
    }
    request.onProgress?.call('Finding the dead parameters');
    final report = await _analyzer.analyze(request.projectPath, runner);
    if (report.fixes.isEmpty) {
      return _nothingToDo('No dead parameter code can remove');
    }
    final batch = report.batch;
    request.onProgress?.call('Removing the dead parameters');
    final changed = await writer.writeFix(
      request.projectPath,
      batch.fix,
      'Removing dead parameters',
    );
    request.onFilesDone?.call(changed, succeeded: true);
    return (
      summary: [
        'Removed ${batch.parameters.count(AppStrings.parameterNoun)} from '
            '${batch.functions.count(AppStrings.functionNoun)}',
        if (batch.deferred > 0)
          'Run it again for ${batch.deferred.count(AppStrings.functionNoun)} '
              'more',
      ].join(AppStrings.factSeparator),
      changedFiles: changed,
    );
  }
}
