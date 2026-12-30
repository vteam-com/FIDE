part of 'code_edit_agent.dart';

/// Carries out by code the requests asking plainly for one thing FIDE does
/// ([PlainRequest]), before any model round: seconds sooner, and right
/// whatever the model loaded. A new kind of request is one method here,
/// listed in [carryOut].
class CodeFirst {
  /// Creates what runs the tools of [_skills] through [_runner], and what
  /// is no tool through [_tools]' hooks.
  const CodeFirst(this._skills, this._runner, this._tools);

  static final Logger _logger = Logger('CodeFirst');

  final AgentSkills _skills;

  final SkillRunner _runner;

  final AgentFileTools _tools;

  CodeEditHooks get _hooks => _tools.hooks;

  /// What code did of [request]; null for one the model carries out alone.
  Future<CodeOutcome?> carryOut(String request) async =>
      await _renamed(request) ??
      await _platformChanged(request) ??
      await _problemsFixed(request);

  /// What renaming the declaration [request] names did, when it asks only
  /// for that ([PlainRequest.rename]): the rename_symbol step the model
  /// would call. Null, the model taking over, for a rename code can't make,
  /// such as a name declared in several files or none.
  Future<CodeOutcome?> _renamed(String request) async {
    final rename = PlainRequest.rename(request);
    if (rename == null || _hooks.renameSymbol == null) return null;
    final outcome = await _call(request, AgentSkills.renameSymbolName, {
      DataKeys.name: rename.name,
      DataKeys.newName: rename.newName,
      DataKeys.path: ?rename.path,
    });
    if (outcome.failed) {
      _logger.info('Left the rename $rename to the model: ${outcome.text}');
      return null;
    }
    return CodeOutcome.done(outcome.text, changed: true);
  }

  /// How adding or removing the platform [request] names went, when it asks
  /// only for that ([PlainRequest.platform]). A refusal, such as of a
  /// platform holding files Git has no copy of, is the answer too: no model
  /// does better by hand.
  Future<CodeOutcome?> _platformChanged(String request) async {
    final asked = PlainRequest.platform(request);
    if (asked == null) return null;
    final change = asked.adds ? _hooks.addPlatform : _hooks.removePlatform;
    if (change == null) return null;
    final outcome = await _call(
      request,
      asked.adds ? AgentSkills.addPlatformName : AgentSkills.removePlatformName,
      {DataKeys.platform: asked.platform.name},
    );
    return CodeOutcome.done(outcome.text, changed: !outcome.failed);
  }

  /// What FIDE's fixes did of the problems `dart analyze` finds, when
  /// [request] asks only to fix them ([PlainRequest.problems]); those left,
  /// which need judgment, go to the model with their code.
  Future<CodeOutcome?> _problemsFixed(String request) async {
    final asked = PlainRequest.problems(request);
    final diagnostics = _hooks.insights?.diagnostics;
    if (asked == null || diagnostics == null) return null;
    Future<List<DartDiagnostic>> found() async => [
      for (final diagnostic in await diagnostics(ProjectPaths.wholeProject))
        if (asked.contains(diagnostic.tone)) diagnostic,
    ];
    try {
      final before = await found();
      if (before.isEmpty) {
        return const CodeOutcome.done(
          AiStrings.aiNoProblemLeft,
          changed: false,
        );
      }
      final done = [
        if (before.any((problem) => problem.tone == StatusTone.error))
          ...await _repaired(),
        // Asked for again, as fixing the errors shows other problems
        ...await _quickFixed({
          for (final problem in await found()) problem.code,
        }),
      ];
      final left = await found();
      final fixed = AiStrings.aiProblemsFixedByCode(done);
      if (left.isEmpty) return CodeOutcome.done(fixed, changed: true);
      return CodeOutcome.begun(
        [
          if (done.isNotEmpty) fixed,
          AiStrings.aiProblemsLeft(
            await _tools.withSourceLines(
              AgentReports.diagnostics(
                left,
                projectPath: _tools.projectPath,
                path: ProjectPaths.wholeProject,
              ),
            ),
          ),
        ].join('\n\n'),
        changed: left.length != before.length,
      );
    } on StateError catch (error) {
      _logger.warning('Left the problems to the model: ${error.message}');
      return null;
    }
  }

  /// What fixing the compile errors by code did, a line each.
  Future<List<String>> _repaired() async =>
      (await _hooks.fixCompileErrors?.call())?.done ?? const [];

  /// What the quick fixes clearing problems of [codes] did, a line each.
  Future<List<String>> _quickFixed(Set<String> codes) async {
    final run = _hooks.runQuickFix;
    if (run == null) return const [];
    final done = <String>[];
    for (final fix in QuickFix.clearing(codes)) {
      _hooks.onStep('${AgentSkills.quickFixIcon} ${fix.label}');
      done.add(await run(fix, analyzerOnly: true));
    }
    return done;
  }

  /// Runs the tool [name] a request to edit is offered for [request].
  Future<SkillResult> _call(
    String request,
    String name,
    Map<String, dynamic> arguments,
  ) => _runner.run(_skills.of(edits: true, request: request), name, arguments);
}
