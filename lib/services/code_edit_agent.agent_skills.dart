part of 'code_edit_agent.dart';

/// Every tool the agent may offer the model, for the user to see: those
/// [reading] the project, which a question gets, then those [changing] it,
/// which a change adds.
typedef SkillCatalog = ({List<AiSkill> reading, List<AiSkill> changing});

/// A tool reading one topic of the project, offered only to a request its
/// words [asks] about, and only when it changes the project if
/// [editsOnly].
typedef _TopicSkill = ({
  AiSkill skill,
  bool editsOnly,
  bool Function(String request) asks,
});

/// Which tools the agent offers the model for each request, among the
/// [ReadingSkills], the [InsightSkills] and the [EditingSkills].
class AgentSkills {
  /// Name of the tool running FIDE's whole-project fixes.
  static const String quickFixName = 'run_quick_fix';

  /// The icon of the steps running those fixes.
  static const String quickFixIcon = '🪄';

  /// Name of the tool checking whether the project builds.
  static const String checkBuildName = 'check_build';

  /// The icon of the steps checking it.
  static const String checkBuildIcon = '🔨';

  /// Name of the tool running Flutter, Dart and CocoaPods commands.
  static const String commandName = 'run_command';

  /// Name of the tool renaming and moving files, imports following them.
  static const String renameName = 'rename_file';

  /// Name of the tool renaming a declaration and its uses.
  static const String renameSymbolName = 'rename_symbol';

  /// Name of the tool correcting a misspelled word everywhere.
  static const String fixSpellingName = 'fix_spelling';

  /// Name of the tool adding a platform to the app.
  static const String addPlatformName = 'add_platform';

  /// Name of the tool removing a platform from the app.
  static const String removePlatformName = 'remove_platform';

  /// What the tools do to the project's files.
  final AgentFileTools _tools;

  /// What the tools call beyond the files.
  final CodeEditHooks _hooks;

  /// Checks the build, code repairing it first.
  late final BuildRepairs repairs = BuildRepairs(_hooks, _tools);

  /// The tools reading the project.
  late final ReadingSkills _reading = ReadingSkills(_tools);

  /// The tools changing it.
  late final EditingSkills _editing = EditingSkills(_tools, _hooks, repairs);

  /// The tools reading what FIDE knows of it; null when the caller reads
  /// none.
  late final InsightSkills? _insights = switch (_hooks.insights) {
    null => null,
    final insights => InsightSkills(_tools, insights),
  };

  /// Creates the skills running [_tools] and [_hooks].
  AgentSkills(this._tools, this._hooks);

  /// The tools the model may call: reading the project always, and those
  /// reading a topic (uses, problems, changes) when the [request] names
  /// it; finding declarations and editing it when [edits], renaming a
  /// declaration when it also asks to rename, running the tests when it
  /// also names them, running the commands FIDE allows and
  /// FIDE's own whole-project [fixes], only those the request names, when
  /// the caller runs them.
  List<AiSkill> of({
    required bool edits,
    List<QuickFix> fixes = const [],
    String request = '',
  }) => _offered(
    edits: edits,
    fixes: fixes,
    names: (topic) => topic.asks(request),
  );

  /// Every tool the model may be offered, the quick fix tool naming every
  /// fix, whereas a request is offered only the fixes it names; the
  /// caller's hooks decide which of the rename, command, quick fix and
  /// topic tools are there.
  SkillCatalog get catalog {
    bool every(_TopicSkill _) => true;
    final reading = _offered(edits: false, names: every);
    return (
      reading: reading,
      changing: [
        for (final skill in _offered(
          edits: true,
          fixes: QuickFix.values,
          names: every,
        ))
          if (!reading.contains(skill)) skill,
      ],
    );
  }

  /// The tools of a request changing the project when [edits], else
  /// reading it, offered [fixes] and the topic tools [names] tells it
  /// names: the one list both [of] and [catalog] read.
  List<AiSkill> _offered({
    required bool edits,
    List<QuickFix> fixes = const [],
    required bool Function(_TopicSkill topic) names,
  }) {
    List<AiSkill> topical({required bool editsOnly}) => [
      for (final topic in _topics)
        if (topic.editsOnly == editsOnly && names(topic)) topic.skill,
    ];
    return [
      ..._reading.always,
      ...topical(editsOnly: false),
      if (edits) ...[
        if (_renameTopic case final topic? when names(topic)) topic.skill,
        ..._reading.forEdits,
        ..._editing.always,
        ...topical(editsOnly: true),
        ?_editing.renameFile,
        ?_editing.command,
        ?_editing.quickFix(fixes),
      ],
    ];
  }

  /// The tools reading one topic of the project, each offered only to a
  /// request naming its topic, as a local model offered tools its task
  /// doesn't need does worse: offered every one, qwen3-coder, its feature
  /// built, ran tests the app hadn't and analyzed each file again, 12
  /// steps instead of 8. Those reading [AgentInsights] are left out when
  /// the caller reads none.
  late final List<_TopicSkill> _topics = [
    (
      skill: _reading.fileDependencies,
      editsOnly: false,
      asks: PromptIntent.asksAboutFileDependencies,
    ),
    if (_insights case final insights?) ...[
      (
        skill: insights.references,
        editsOnly: false,
        asks: PromptIntent.asksAboutUses,
      ),
      (
        skill: insights.diagnostics,
        editsOnly: false,
        asks: PromptIntent.asksAboutProblems,
      ),
      (
        skill: insights.findings,
        editsOnly: false,
        asks: PromptIntent.asksAboutFindings,
      ),
      (
        skill: insights.gitChanges,
        editsOnly: false,
        asks: PromptIntent.asksAboutChanges,
      ),
      (
        skill: insights.runTests,
        editsOnly: true,
        asks: PromptIntent.asksAboutTests,
      ),
    ],
    if (_hooks.fixSpelling case final fixSpelling?)
      (
        skill: _editing.fixSpelling(fixSpelling),
        editsOnly: true,
        asks: PromptIntent.asksAboutSpelling,
      ),
    for (final (name, icon, description, change) in [
      (addPlatformName, '📱', AiStrings.addPlatformTool, _hooks.addPlatform),
      (
        removePlatformName,
        '🗑️',
        AiStrings.removePlatformTool,
        _hooks.removePlatform,
      ),
    ])
      if (change != null)
        (
          skill: EditingSkills.platform(name, icon, description, change),
          editsOnly: true,
          asks: PromptIntent.asksAboutPlatforms,
        ),
  ];

  /// The rename_symbol tool, offered to an edit asking to rename, ahead of
  /// the edit tools: listed after them, qwen3-coder used it in no run of
  /// 3, renaming with replace_in_file; first, in 2. Null when the caller
  /// renames none.
  late final _TopicSkill? _renameTopic = switch (_editing.renameSymbol) {
    null => null,
    final skill => (
      skill: skill,
      editsOnly: true,
      asks: PromptIntent.asksToRename,
    ),
  };
}
