part of 'quick_fix_handler.dart';

/// [ClassSplitWriter] runs on files one after the other, each planned on
/// the files written by the runs before it, written as every split is, the
/// tabs of the part files it empties following, each file reported as a
/// step; a
/// file that can't be changed safely is left as it is, [skipped] saying
/// why; Cancel stops them before the next file is written.
class _SplitRun {
  /// Creates the runs splitting with [_splitter], for [_request], whose
  /// steps they report and whose cancel stops them.
  _SplitRun(this._splitter, this._request);

  final QuickFixRequest _request;

  final ClassSplitWriter _splitter;

  /// Whether the user stopped the runs, before the end.
  bool cancelled = false;

  /// Every file written or deleted, by absolute path.
  final Set<String> changed = {};

  /// What each run that changed its file did, in run order.
  final List<ClassSplitResult> results = [];

  /// Each file left as it is, by name, with why.
  final List<String> skipped = [];

  /// Runs the splitter on each of [paths], only on its widgets' `State`s
  /// when [statesOnly], reporting each as [verb] it, until the user
  /// cancels: a file planned meanwhile isn't written.
  Future<void> run(
    Iterable<String> paths, {
    required String verb,
    bool statesOnly = false,
  }) async {
    final all = paths.toList();
    for (final (index, path) in all.indexed) {
      if (_isCancelled) break;
      _request.onProgress?.call(
        QualityStrings.verbPathValueOfAllCount(
          verb,
          p.basename(path),
          (index + 1).localized,
          all.length.localized,
        ),
      );
      _request.onFileStart?.call(path);
      try {
        final result = await _splitter.split(
          projectPath: _request.projectPath,
          filePath: path,
          statesOnly: statesOnly,
          cancel: _request.cancel,
        );
        changed
          ..addAll(result.files.keys)
          ..addAll(result.mergedFiles.keys);
        results.add(result);
        _request.onFilesDone?.call({
          path,
          ...result.files.keys,
          ...result.mergedFiles.keys,
        }, succeeded: true);
      } on AiCancelledException {
        cancelled = true;
        break;
      } on ClassSplitException catch (e) {
        skipped.add('${p.basename(path)}: ${e.message}');
        _request.onFilesDone?.call([path], succeeded: false);
      }
    }
  }

  /// Whether the user asked to stop, noting it in [cancelled].
  bool get _isCancelled =>
      cancelled = cancelled || (_request.cancel?.isCancelled ?? false);

  /// The outcome of the runs, [done] saying what they did, after
  /// `Cancelled` when the user stopped them, then the files left and why.
  QuickFixOutcome outcome(String done) => (
    summary: [
      if (cancelled) QualityStrings.cancelled,
      done,
      if (skipped.isNotEmpty) QualityStrings.leftSkipped(skipped.join('; ')),
    ].join('; '),
    changedFiles: changed.toList(),
  );
}
