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

/// The tools the agent offers the model, each running one of the
/// [AgentFileTools] or one of the [CodeEditHooks].
class AgentSkills {
  /// Name of the tool running FIDE's whole-project fixes.
  static const String quickFixName = 'run_quick_fix';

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
      ..._readSkills,
      ...topical(editsOnly: false),
      if (edits) ...[
        if (_renameTopic case final topic? when names(topic)) topic.skill,
        ..._lookupSkills,
        ..._editSkills,
        ...topical(editsOnly: true),
        ?_renameSkill(),
        ?_commandSkill(),
        ?_quickFixSkill(fixes),
      ],
    ];
  }

  /// The tools reading the project.
  late final List<AiSkill> _readSkills = [
    AiSkill(
      name: 'list_files',
      icon: '📂',
      description: 'Lists the files under a project folder, recursively.',
      parameters: {
        DataKeys.path: 'Folder relative to the project root, or "."',
      },
      run: (args) => _tools.listFiles(_argument(args, DataKeys.path)),
    ),
    AiSkill(
      name: 'search',
      icon: '🔍',
      description: AiStrings.searchTool,
      parameters: {'text': 'Text to find, such as a class or method name'},
      run: (args) => _tools.search(_argument(args, DataKeys.text)),
    ),
    AiSkill(
      name: 'read_file',
      icon: '👓',
      description: AiStrings.readFileTool,
      parameters: {DataKeys.path: AiStrings.toolPathParameter},
      optionalParameters: {
        'start_line': 'First line to return, from 1; the default',
      },
      run: (args) => _tools.readFile(
        _argument(args, DataKeys.path),
        startLine: int.tryParse('${args['start_line']}') ?? 1,
      ),
    ),
    AiSkill(
      name: 'outline_file',
      icon: '🗂️',
      description: AiStrings.outlineFileTool,
      parameters: {DataKeys.path: AiStrings.toolDartFileParameter},
      run: (args) => _tools.outlineFile(_argument(args, DataKeys.path)),
    ),
    AiSkill(
      name: 'project_declarations',
      icon: '📊',
      description: AiStrings.projectDeclarationsTool,
      parameters: {
        DataKeys.kind:
            'function (methods, getters and setters too), class, method, '
            'field, variable, enum, mixin, extension, type (every type) or '
            'any',
      },
      optionalParameters: {
        'folder': 'Project folder to read, such as test; lib by default',
        'name_contains': 'Only names holding this text, whatever its case',
      },
      run: (args) => _tools.projectDeclarations(
        _argument(args, DataKeys.kind),
        folder: '${args['folder'] ?? ProjectPaths.libFolder}',
        nameHolds: args['name_contains']?.toString(),
      ),
    ),
    AiSkill(
      name: 'package_usage',
      icon: '📦',
      description: AiStrings.packageUsageTool,
      parameters: {'package': 'Package name, as pubspec.yaml lists it'},
      run: (args) => _tools.packageUsage(_argument(args, 'package')),
    ),
  ];

  /// The tools reading one topic of the project, each offered only to a
  /// request naming its topic, as a local model offered tools its task
  /// doesn't need does worse: offered every one, qwen3-coder, its feature
  /// built, ran tests the app hadn't and analyzed each file again, 12
  /// steps instead of 8. Those reading [AgentInsights] are left out when
  /// the caller reads none.
  late final List<_TopicSkill> _topics = [
    (
      skill: _fileDependenciesSkill,
      editsOnly: false,
      asks: PromptIntent.asksAboutFileDependencies,
    ),
    if (_hooks.insights case final insights?) ...[
      (
        skill: _referencesSkill(insights),
        editsOnly: false,
        asks: PromptIntent.asksAboutUses,
      ),
      (
        skill: _diagnosticsSkill(insights),
        editsOnly: false,
        asks: PromptIntent.asksAboutProblems,
      ),
      (
        skill: _findingsSkill(insights),
        editsOnly: false,
        asks: PromptIntent.asksAboutFindings,
      ),
      (
        skill: _gitChangesSkill(insights),
        editsOnly: false,
        asks: PromptIntent.asksAboutChanges,
      ),
      (
        skill: _runTestsSkill(insights),
        editsOnly: true,
        asks: PromptIntent.asksAboutTests,
      ),
    ],
    if (_hooks.fixSpelling case final fixSpelling?)
      (
        skill: _fixSpellingSkill(fixSpelling),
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
          skill: _platformSkill(name, icon, description, change),
          editsOnly: true,
          asks: PromptIntent.asksAboutPlatforms,
        ),
  ];

  /// The rename_symbol tool, offered to an edit asking to rename, ahead of
  /// the edit tools: listed after them, qwen3-coder used it in no run of
  /// 3, renaming with replace_in_file; first, in 2. Null when the caller
  /// renames none.
  late final _TopicSkill? _renameTopic = switch (_renameSymbolSkill()) {
    null => null,
    final skill => (
      skill: skill,
      editsOnly: true,
      asks: PromptIntent.asksToRename,
    ),
  };

  /// The tools reading the project that only a change gets, its request
  /// naming what to change: offered find_declaration, gemma4 failed
  /// "Which class runs dart analyze?" 7 times in 8, most often answering
  /// without a search, against 3 in 8 without it.
  late final List<AiSkill> _lookupSkills = [
    AiSkill(
      name: 'find_declaration',
      icon: '🎯',
      description: AiStrings.findDeclarationTool,
      parameters: {DataKeys.name: AiStrings.toolDeclarationParameter},
      run: (args) => _tools.findDeclaration(_argument(args, DataKeys.name)),
    ),
  ];

  /// The tools changing the project and checking it.
  late final List<AiSkill> _editSkills = [
    AiSkill(
      name: 'replace_in_file',
      icon: '✏️',
      description: AiStrings.replaceInFileTool,
      parameters: {
        DataKeys.path: AiStrings.toolPathParameter,
        'old_text': 'Exact text to replace, including whitespace',
        'new_text': 'Replacement text',
      },
      optionalParameters: {
        'replace_all': '"true" to replace every occurrence, as for a rename',
      },
      changesProject: true,
      run: (args) => _tools.replaceInFile(
        _argument(args, DataKeys.path),
        _argument(args, 'old_text'),
        _argument(args, 'new_text'),
        all: '${args['replace_all']}'.toLowerCase() == 'true',
      ),
    ),
    AiSkill(
      name: 'write_file',
      icon: '✏️',
      description: 'Creates or overwrites a project file with new content.',
      parameters: {
        DataKeys.path: AiStrings.toolPathParameter,
        'content': 'The complete new file content',
      },
      changesProject: true,
      run: (args) async {
        final path = _argument(args, DataKeys.path);
        final content = _argument(args, 'content');
        if (await _tools.copiedFrom(path, content) case final original?) {
          throw FormatException(
            '$path would be a copy of $original: call $renameName to '
            'rename or move it.',
          );
        }
        return _tools.write(path, content);
      },
    ),
    AiSkill(
      name: 'check_build',
      icon: '🔨',
      description: AiStrings.checkBuildTool,
      // A parameter, as qwen3-coder can leave a call with none unclosed,
      // which Ollama then fails to read
      parameters: {'changes': 'What you changed, in a few words'},
      usesArguments: false,
      run: (_) async {
        final errors = await _hooks.checkBuild();
        return errors.isEmpty
            ? 'Build succeeded.'
            : (await _tools.withSourceLines(errors))
                  .truncated(AppMetric.aiBuildErrorChars);
      },
    ),
  ];

  /// The tool listing where the project uses a declaration, each use with
  /// the declaration holding it, through [insights].
  AiSkill _referencesSkill(AgentInsights insights) => AiSkill(
    name: 'find_references',
    icon: '🔗',
    description: AiStrings.findReferencesTool,
    parameters: {DataKeys.name: AiStrings.toolDeclarationParameter},
    run: (args) => _tools.findReferences(
      _argument(args, DataKeys.name),
      insights.findReferences,
    ),
  );

  /// The tool telling what `dart analyze` finds in a file or folder,
  /// through [insights].
  AiSkill _diagnosticsSkill(AgentInsights insights) => AiSkill(
    name: 'diagnostics',
    icon: '🩺',
    description: AiStrings.diagnosticsTool,
    parameters: {DataKeys.path: AiStrings.toolScopeParameter},
    run: (args) async {
      final path = _scopeOf(args);
      return AgentReports.diagnostics(
        await insights.diagnostics(path),
        projectPath: _tools.files.root,
        path: path,
      );
    },
  );

  /// The tool [name], shown with [icon], doing what [description] tells to
  /// a platform of the project through [change].
  static AiSkill _platformSkill(
    String name,
    String icon,
    String description,
    PlatformChange change,
  ) {
    final platforms = [
      for (final platform in FlutterPlatform.values) platform.name,
    ].join(', ');
    return AiSkill(
      name: name,
      icon: icon,
      description: description,
      parameters: {DataKeys.platform: AiStrings.platformParameter(platforms)},
      changesProject: true,
      run: (args) {
        final written = _argument(args, DataKeys.platform);
        final platform = FlutterPlatform.named(written);
        if (platform == null) {
          throw FormatException(AiStrings.unknownPlatform(written, platforms));
        }
        return change(platform);
      },
    );
  }

  /// The tool listing what a Dart file depends on and what depends on it.
  late final AiSkill _fileDependenciesSkill = AiSkill(
    name: 'file_dependencies',
    icon: '🕸️',
    description: AiStrings.fileDependenciesTool,
    parameters: {DataKeys.path: AiStrings.toolDartFileParameter},
    run: (args) => _tools.fileDependencies(_argument(args, DataKeys.path)),
  );

  /// One word, as [_fixSpellingSkill] takes it: letters alone, none a
  /// capital after a lowercase one, which starts another word of a name.
  static final RegExp _oneWord = RegExp(
    r'^(?:\p{Lu}?\p{Ll}+|\p{Lu}+)$',
    unicode: true,
  );

  /// The tool correcting a misspelled word everywhere through
  /// [fixSpelling], both words in lowercase, as the correction then takes
  /// the case of each place it goes.
  AiSkill _fixSpellingSkill(SpellingCorrection fixSpelling) => AiSkill(
    name: fixSpellingName,
    icon: '✏️',
    description: AiStrings.fixSpellingTool,
    parameters: {
      DataKeys.word: AiStrings.misspelledWordParameter,
      DataKeys.correction: AiStrings.correctionParameter,
    },
    changesProject: true,
    run: (args) async {
      String word(String name) {
        final written = _argument(args, name).trim();
        if (!_oneWord.hasMatch(written)) {
          throw FormatException(AiStrings.notOneWord(written));
        }
        return written.toLowerCase();
      }

      final misspelled = word(DataKeys.word);
      final correction = word(DataKeys.correction);
      final paths = ProjectPaths(_tools.files.root);
      final changed = [
        for (final file in await fixSpelling(misspelled, correction))
          paths.relativeOf(file),
      ]..sort();
      // Nothing written is a failure, so no reply claims a change
      if (changed.isEmpty) {
        throw FormatException(AiStrings.wordNotFound(misspelled));
      }
      return [
        AiStrings.correctedSpelling(
          misspelled,
          correction,
          changed.length.count(AppStrings.fileNoun),
        ),
        ...AgentReports.listed(changed, AppMetric.aiReferencesListed),
      ].join('\n');
    },
  );

  /// The tool listing the problems of a kind FIDE's analyses find in the
  /// whole project, through [insights].
  AiSkill _findingsSkill(AgentInsights insights) {
    final kinds = [
      for (final kind in FindingKind.values) '${kind.id} (${kind.about})',
    ].join(', ');
    return AiSkill(
      name: 'project_findings',
      icon: '🔎',
      description: AiStrings.projectFindingsTool,
      parameters: {DataKeys.kind: AiStrings.findingKindParameter(kinds)},
      run: (args) async {
        final written = _argument(args, DataKeys.kind);
        final kind = FindingKind.named(written);
        if (kind == null) {
          throw FormatException(AiStrings.unknownFindingKind(written, kinds));
        }
        return _tools.projectFindings(kind, insights.findings);
      },
    );
  }

  /// The tool telling what changed in a file or folder since the last
  /// commit, through [insights].
  AiSkill _gitChangesSkill(AgentInsights insights) => AiSkill(
    name: 'git_changes',
    icon: '🕘',
    description: AiStrings.gitChangesTool,
    parameters: {DataKeys.path: AiStrings.toolScopeParameter},
    run: (args) async =>
        AgentReports.gitChanges(await insights.gitChanges(_scopeOf(args))),
  );

  /// The tool running the tests of a file or folder, through [insights].
  AiSkill _runTestsSkill(AgentInsights insights) => AiSkill(
    name: 'run_tests',
    icon: '🧪',
    description: AiStrings.runTestsTool,
    parameters: {
      DataKeys.path: 'Test file or folder, such as test/cart_test.dart',
    },
    run: (args) async =>
        AgentReports.testRun(await insights.runTests(_scopeOf(args))),
  );

  /// The tool renaming or moving a project file or folder, the imports
  /// naming it following it; null when the caller renames none.
  AiSkill? _renameSkill() {
    final renameFile = _hooks.renameFile;
    if (renameFile == null) return null;
    final files = _tools.files;
    return AiSkill(
      name: renameName,
      icon: '🏷️',
      description: AiStrings.renameFileTool,
      parameters: {
        DataKeys.path: 'File or folder relative to the project root',
        DataKeys.newPath: 'Its new path, relative to the project root',
      },
      changesProject: true,
      run: (args) async {
        final from = files.resolve(_argument(args, DataKeys.path));
        final to = files.resolve(_argument(args, DataKeys.newPath));
        final written = await renameFile(from, to);
        final others = written
            .where((path) => path != to && !p.isWithin(to, path))
            .length;
        return 'Renamed ${ProjectPaths(files.root).relativeOf(from)} to '
            '${ProjectPaths(files.root).relativeOf(to)}'
            '${others == 0 ? '; no other file imports it.' : ', and pointed the imports of $others other files at it.'}';
      },
    );
  }

  /// The tool renaming a declaration and every use of it, checked to
  /// compile; null when the caller renames none.
  AiSkill? _renameSymbolSkill() {
    final renameSymbol = _hooks.renameSymbol;
    if (renameSymbol == null) return null;
    return AiSkill(
      name: renameSymbolName,
      icon: '🏷️',
      description: AiStrings.renameSymbolTool,
      parameters: {
        DataKeys.name: AiStrings.toolDeclarationParameter,
        DataKeys.newName: 'Its new name',
      },
      optionalParameters: {
        DataKeys.path:
            'Dart file declaring it, when several files declare the name',
      },
      changesProject: true,
      run: (args) => DeclarationRename(_tools.files, renameSymbol).rename(
        _argument(args, DataKeys.name),
        _argument(args, DataKeys.newName),
        path: switch (args[DataKeys.path]) {
          null => null,
          final path => ProjectPaths(
            _tools.files.root,
          ).relativeOf(_tools.files.resolve('$path')),
        },
      ),
    );
  }

  /// The tool running one of the [ProjectCommand]s FIDE allows, such as
  /// `flutter pub upgrade`, in a project folder; null when the caller runs
  /// none.
  AiSkill? _commandSkill() {
    final runCommand = _hooks.runCommand;
    if (runCommand == null) return null;
    return AiSkill(
      name: commandName,
      icon: '💻',
      description:
          'Runs one command in the project and returns how it went, the '
          'files it changed and its output. flutter pub upgrade <package> '
          'updates a package, even an indirect one, within the pubspec.yaml '
          'constraints; pod install runs in folder ios. Run the commands a '
          'change needs yourself: never ask the user to. Allowed: '
          '${ProjectCommand.allowed}.',
      parameters: {'command': 'The command line, such as flutter pub get'},
      optionalParameters: {'folder': AiStrings.toolFolderParameter},
      changesProject: true,
      run: (args) => runCommand(
        ProjectCommand.parse(_argument(args, 'command')),
        _tools.files.resolve('${args['folder'] ?? '.'}'),
      ),
    );
  }

  /// The tool running one of FIDE's whole-project [fixes]; null when there
  /// are none or the caller runs none.
  AiSkill? _quickFixSkill(List<QuickFix> fixes) {
    final runQuickFix = _hooks.runQuickFix;
    if (runQuickFix == null || fixes.isEmpty) return null;
    return AiSkill(
      name: quickFixName,
      icon: '🪄',
      description:
          'Has FIDE do a whole-project fix itself, faster and safer than '
          'editing files: ${[for (final fix in fixes) '${fix.name} ${fix.purpose}'].join('; ')}. '
          'Returns what it changed and what it left for you.',
      parameters: {
        DataKeys.name: 'One of ${fixes.map((fix) => fix.name).join(', ')}',
      },
      changesProject: true,
      run: (args) {
        final name = _argument(args, DataKeys.name);
        final fix = fixes.where((fix) => fix.name == name).firstOrNull;
        if (fix == null) throw FormatException('Unknown quick fix "$name"');
        return runQuickFix(fix);
      },
    );
  }

  /// The string argument [name] of a skill call.
  ///
  /// Throws a [FormatException] when the model left it out.
  static String _argument(Map<String, dynamic> arguments, String name) {
    final value = arguments[name];
    if (value == null) throw FormatException('Missing argument "$name"');
    return value.toString();
  }

  /// The file or folder a topic tool's call names, relative to the
  /// project root, normalized, `.` for all of it.
  ///
  /// Throws a [FormatException] when it lies outside the project.
  String _scopeOf(Map<String, dynamic> arguments) => ProjectPaths(
    _tools.files.root,
  ).relativeOf(_tools.files.resolve(_argument(arguments, DataKeys.path)));
}
