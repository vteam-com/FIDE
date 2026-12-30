part of 'compile_error_fixer.dart';

/// One run of a [CompileErrorFixer] on a project: finding fixes, making
/// them and reading the errors left, until none is found.
class _FixRun {
  /// Creates the run on the project at [_projectPath], whose errors
  /// [_source] tells and whose fixes [_finders] find.
  _FixRun(
    this._projectPath, {
    required this._source,
    required this._finders,
    required this._cancel,
    required this._onProgress,
  });

  /// How many parts fixes made together are cut in when one is wrong.
  static const int _parts = 2;

  final String _projectPath;

  final CompileErrorSource _source;

  final List<ErrorFixFinder> _finders;

  final AiCancelToken? _cancel;

  final void Function(String step)? _onProgress;

  /// The files as they were before each change kept, the first first.
  final List<FileSnapshot> _changes = [];

  /// What the changes kept did, a line each.
  final List<String> _done = [];

  /// The fixes undone, as their errors tell them, never made again.
  final Set<(CompileErrorIdentity, String title)> _refused = {};

  /// Whether each file asked about is code FIDE may change.
  final Map<String, bool> _editable = {};

  /// Fixes all it can, putting every file back if it fails or is stopped.
  Future<CompileFixResult> toEnd() async {
    try {
      var errors = await _errors();
      for (var round = 0; round < AppMetric.compileFixRounds; round++) {
        final fixes = await _nextFixes(errors);
        if (fixes.isEmpty) break;
        _onProgress?.call(
          QualityStrings.fixingErrors(fixes.length.count(AppStrings.errorNoun)),
        );
        errors = await _make(fixes, errors);
      }
      return CompileFixResult(
        done: _done,
        changedFiles: [
          ...{for (final change in _changes) ...change.paths},
        ]..sort(),
        left: errors,
      );
    } catch (_) {
      for (final change in _changes.reversed) {
        await change.restore();
      }
      rethrow;
    }
  }

  /// The project's errors as its files are now.
  Future<List<CompileError>> _errors() async {
    final errors = await _source.errors(stop: _cancel?.whenCancelled);
    _cancel?.throwIfCancelled();
    return errors ?? (throw StateError(QualityStrings.compileErrorsUnread));
  }

  /// The fixes of [errors] to make together: those of the first finder
  /// having some, of their first stage, one per error, none changing what
  /// another does.
  Future<List<ErrorFix>> _nextFixes(List<CompileError> errors) async {
    for (final finder in _finders) {
      final found = [
        for (final fix in await finder.fixesOf(errors, cancel: _cancel))
          if (!_refused.contains((fix.error.identity, fix.title)))
            if (await _canEdit(fix.paths)) fix,
      ];
      _cancel?.throwIfCancelled();
      if (found.isEmpty) continue;
      final stage = FixStage.values.firstWhere(
        (stage) => found.any((fix) => fix.stage == stage),
      );
      return _apart([
        for (final fix in found)
          if (fix.stage == stage) fix,
      ]);
    }
    return const [];
  }

  /// Whether every one of [paths] is hand-written code of the project: a
  /// generated file is written again, a package's is not the user's.
  Future<bool> _canEdit(Set<String> paths) async {
    for (final path in paths) {
      if (!(_editable[path] ??=
          p.isWithin(_projectPath, path) &&
          await ParsedSourceFile.readsAsHandWrittenDart(path))) {
        return false;
      }
    }
    return true;
  }

  /// [fixes] without those whose edits overlap an earlier one's, which wait
  /// for the next round; the same edit twice is one.
  static List<ErrorFix> _apart(List<ErrorFix> fixes) {
    final kept = <ErrorFix>[];
    final edits = <String, List<TextEdit>>{};
    for (final fix in fixes) {
      final clashes = fix.edits.entries.any(
        (file) => file.value.any(
          (edit) =>
              edits[file.key]?.any(
                (other) => other != edit && other.overlaps(edit),
              ) ??
              false,
        ),
      );
      if (clashes) continue;
      kept.add(fix);
      for (final MapEntry(:key, :value) in fix.edits.entries) {
        (edits[key] ??= []).addAll(value);
      }
    }
    return kept;
  }

  /// Makes [fixes], of [errors], keeping them when the errors left tell
  /// they were right; else undoes them and tries the first of [_parts]
  /// parts of them, so a wrong one is ruled out alone. Returns the errors left.
  Future<List<CompileError>> _make(
    List<ErrorFix> fixes,
    List<CompileError> errors,
  ) async {
    final paths = {for (final fix in fixes) ...fix.paths};
    final before = await FileSnapshot.take(paths);
    _changes.add(before);
    for (final path in paths) {
      await File(path)
          .writeAsString(_fixed(before.contentOf(path)!, path, fixes));
    }
    _source.didWrite(paths);
    final left = await _errors();
    if (_areRight(fixes, errors, left)) {
      _done.addAll(_told(fixes));
      return left;
    }
    await before.restore();
    _changes.removeLast();
    _source.didWrite(paths);
    if (fixes case [final wrong]) {
      _refused.add((wrong.error.identity, wrong.title));
      return _errors();
    }
    await _errors();
    return _make(fixes.sublist(0, fixes.length ~/ _parts), errors);
  }

  /// What [fixes] did, a line each, one clearing several errors at once told
  /// where the first of them was.
  List<String> _told(List<ErrorFix> fixes) {
    final made = <(String title, String paths, String edits)>{};
    return [
      for (final fix in fixes)
        if (made.add((fix.title, fix.paths.join(), fix.edits.values.join())))
          fix.shownIn(_projectPath),
    ];
  }

  /// [content], the file at [path]'s, with what [fixes] change in it.
  static String _fixed(String content, String path, List<ErrorFix> fixes) =>
      {for (final fix in fixes) ?fix.imports[path]}.fold(
        TextEdit.applyAll(content, [
          for (final fix in fixes) ...?fix.edits[path],
        ]),
        withDirective,
      );

  /// Whether [fixes] cleared the errors they fix among those [before],
  /// leaving [after], and added none they can't have revealed.
  static bool _areRight(
    List<ErrorFix> fixes,
    List<CompileError> before,
    List<CompileError> after,
  ) {
    final was = _counted(before);
    final now = _counted(after);
    final fixed = _counted([for (final fix in fixes) fix.error]);
    return fixed.entries.every(
          (error) => (now[error.key] ?? 0) <= was[error.key]! - error.value,
        ) &&
        after.every(
          (error) =>
              now[error.identity]! <= (was[error.identity] ?? 0) ||
              fixes.any((fix) => fix.mayReveal(error)),
        );
  }

  /// How many of [errors] are each one, wherever in its file.
  static Map<CompileErrorIdentity, int> _counted(List<CompileError> errors) {
    final counts = <CompileErrorIdentity, int>{};
    for (final error in errors) {
      counts.update(error.identity, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }
}
