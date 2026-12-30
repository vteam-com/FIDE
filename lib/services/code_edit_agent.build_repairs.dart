part of 'code_edit_agent.dart';

/// Checks the build for the agent, code repairing the errors that have a
/// single right fix before the model reads any: a local model spends steps
/// on an import where code spends none, and gets lost among the errors one
/// mistake causes in many files.
class BuildRepairs {
  /// Creates the repairs checking and repairing through [_hooks], quoting
  /// the code of the errors left with [_tools].
  BuildRepairs(this._hooks, this._tools);

  static final Logger _logger = Logger('BuildRepairs');

  /// What `check_build` answers when nothing fails.
  static const String _succeeded = 'Build succeeded.';

  final CodeEditHooks _hooks;

  final AgentFileTools _tools;

  /// How each check found the build, and how many edits the model had made
  /// by then.
  final List<({BuildState state, int edits})> _checks = [];

  /// The errors code last had no fix for, so it doesn't look again while
  /// nothing changed.
  String? _beyondCode;

  /// How many times code repaired something.
  int get made => _made;

  int _made = 0;

  /// How the build stands now, once repaired.
  Future<BuildState> check() async => repair(await _hooks.checkBuild());

  /// How the build failing with [errors], raw or as [check] tells them,
  /// stands once code repaired what it could: checked again, as building
  /// may show what the analysis can't, when it left no error. Errors out of
  /// Dart code are left whole.
  Future<BuildState> repair(String errors) async {
    final state = await _repaired(errors);
    _checks.add((state: state, edits: _tools.edits.made));
    return state;
  }

  /// Whether the build fails with the very errors it had before the model
  /// edited a file, checked again when the model did since the last check.
  Future<bool> failsAsBeforeEdits() async {
    if (_checks.lastOrNull?.edits != _tools.edits.made) {
      _hooks.onStep(
        '${AgentSkills.checkBuildIcon} ${AgentSkills.checkBuildName}',
      );
      await check();
    }
    final now = _checks.last.state;
    return !now.builds &&
        _checks.any(
          (check) =>
              check.edits == 0 &&
              _failureOf(check.state.errors).failsAs(_failureOf(now.errors)),
        );
  }

  /// What [repair] tells of [errors].
  Future<BuildState> _repaired(String errors) async {
    final fix = _hooks.fixCompileErrors;
    if (errors.isEmpty) return const BuildState('');
    if (fix == null || errors == _beyondCode || !_failureOf(errors).isInDart) {
      return BuildState(errors);
    }
    final CompileFixResult result;
    try {
      result = await fix();
    } on StateError catch (error) {
      _logger.warning('Left the build to the model: ${error.message}');
      return BuildState(errors);
    }
    if (!result.fixedSome) {
      _beyondCode = errors;
      return BuildState(errors);
    }
    _made++;
    final left = result.left.isEmpty
        ? await _hooks.checkBuild()
        : result.left
              .map((error) => error.shownIn(_tools.projectPath))
              .join('\n');
    _beyondCode = left;
    return BuildState(left, repaired: result.done);
  }

  /// [state] as `check_build` tells it: what code repaired, then the errors
  /// left, each with its line of code, or that the build succeeded.
  Future<String> tell(BuildState state) async => [
    if (state.repaired.isNotEmpty) AiStrings.aiAlreadyRepaired(state.repaired),
    state.builds ? _succeeded : await _quoted(state.errors),
  ].join('\n\n');

  /// [errors], each with its line of code, cut to what the model is sent.
  Future<String> _quoted(String errors) async =>
      (await _tools.withSourceLines(errors))
          .truncated(AppMetric.aiBuildErrorChars);

  /// The failure [state] is left with, for the model to fix: its errors
  /// alone, without the tool's stack trace and warnings, each with its line
  /// of code, or where they lie when no Dart file shows them; what code
  /// repaired, so it isn't done again; and what changed since the last
  /// commit, most often the cause.
  Future<String> describe(BuildState state) async {
    final failure = _failureOf(state.errors);
    return [
      AiStrings.aiBuildErrors(await _quoted(failure.errors)),
      if (failure.whereNote.isNotEmpty) failure.whereNote.trimRight(),
      if (state.repaired.isNotEmpty)
        AiStrings.aiAlreadyRepaired(state.repaired),
      if (failure.isInDart) ?await _recentChanges(failure),
    ].join('\n\n');
  }

  /// [errors] as [BuildFailure] reads them.
  BuildFailure _failureOf(String errors) =>
      BuildFailure.read(errors, projectPath: _tools.projectPath);

  /// What changed since the last commit, whole when it is short, else in
  /// the files [failure] names; null when nothing did, or none tells.
  Future<String?> _recentChanges(BuildFailure failure) async {
    final changes = _hooks.insights?.gitChanges;
    if (changes == null) return null;
    var diff = (await changes(ProjectPaths.wholeProject)).diff;
    if (diff.length > AppMetric.aiBuildDiffChars) {
      diff = [
        for (final path in _tools.filesNamedIn(failure.errors))
          (await changes(path)).diff,
      ].where((part) => part.isNotEmpty).join('\n');
    }
    return diff.isEmpty
        ? null
        : AiStrings.aiChangedSinceCommit(
            diff.truncated(AppMetric.aiBuildDiffChars),
          );
  }
}
