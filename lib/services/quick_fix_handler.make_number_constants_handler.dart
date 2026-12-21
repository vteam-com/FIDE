part of 'quick_fix_handler.dart';

/// Runs [QuickFix.makeNumberConstants]: makes each magic number a fresh
/// fCheck analysis finds a named constant of its file.
class MakeNumberConstantsHandler implements QuickFixHandler {
  /// Creates the handler naming with [_fixer], the code resolved by the
  /// runner [_runner] reads, and writing through the writer [_writer]
  /// reads, each null while no project is open.
  const MakeNumberConstantsHandler(this._fixer, this._runner, this._writer);

  final MagicNumberFixer _fixer;

  final ResolvedCodeRunner? Function() _runner;

  final SourceWriter? Function() _writer;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final writer = _writer();
    final runner = _runner();
    if (writer == null || runner == null) {
      return _nothingToDo(AppStrings.noProjectIsOpen);
    }
    final metrics = await request.metrics();
    final sites = [
      for (final issue in metrics.magicNumberIssues)
        MagicNumberSite(
          metrics.absolutePathOf(issue.filePath),
          issue.lineNumber,
          issue.value,
        ),
    ];
    if (sites.isEmpty) return _nothingToDo(QualityStrings.noMagicNumber);
    request.onProgress?.call(QualityStrings.namingTheMagicNumbers);
    final plan = await _fixer.plan(request.projectPath, sites, runner);
    if (plan.replaced == 0) {
      return _nothingToDo(QualityStrings.noMagicNumberCodeCan);
    }
    request.onProgress?.call(QualityStrings.writingTheConstants);
    final changed = await writer.writeFix(
      request.projectPath,
      plan.fix,
      QualityStrings.makingNumberConstants,
    );
    // A number's name lengthens its line: the project's lints may then
    // ask for what the formatter left, such as a trailing comma
    await writer.tidy(changed, codes: const {});
    request.onFilesDone?.call(changed, succeeded: true);
    return (
      summary: [
        QualityStrings.namedNumbersAsConstantsInFiles(
          plan.replaced.count(AppStrings.numberNoun),
          plan.constants.count(AppStrings.constantNoun),
          changed.length.count(AppStrings.fileNoun),
        ),
        for (final MapEntry(key: reason, value: count) in plan.skipped.entries)
          '${count.count(AppStrings.numberNoun)} $reason',
      ].join(AppStrings.factSeparator),
      changedFiles: changed,
    );
  }
}
