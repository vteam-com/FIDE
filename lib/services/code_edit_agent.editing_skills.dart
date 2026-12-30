part of 'code_edit_agent.dart';

/// The agent's tools changing the project: its files, or through what FIDE
/// does itself, each of those null when the caller does none.
class EditingSkills {
  /// Creates the skills editing through [_tools] and [_hooks], checking the
  /// build with [_repairs].
  EditingSkills(this._tools, this._hooks, this._repairs);

  final AgentFileTools _tools;

  final CodeEditHooks _hooks;

  final BuildRepairs _repairs;

  /// The tools changing the project and checking it.
  late final List<AiSkill> always = [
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
      canBePutBack: true,
      run: (args) => _tools.edits.replaceInFile(
        args.required(DataKeys.path),
        args.required('old_text'),
        args.required('new_text'),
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
      canBePutBack: true,
      run: (args) async {
        final path = args.required(DataKeys.path);
        final content = args.required('content');
        if (await _tools.edits.copiedFrom(path, content) case final original?) {
          throw FormatException(
            '$path would be a copy of $original: call ${AgentSkills.renameName} to '
            'rename or move it.',
          );
        }
        return _tools.edits.write(path, content);
      },
    ),
    AiSkill(
      name: AgentSkills.checkBuildName,
      icon: AgentSkills.checkBuildIcon,
      description: AiStrings.checkBuildTool,
      // A parameter, as qwen3-coder can leave a call with none unclosed,
      // which Ollama then fails to read
      parameters: {'changes': 'What you changed, in a few words'},
      usesArguments: false,
      run: (_) async => _repairs.tell(await _repairs.check()),
    ),
  ];

  /// The tool [name], shown with [icon], doing what [description] tells to
  /// a platform of the project through [change].
  static AiSkill platform(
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
        final written = args.required(DataKeys.platform);
        final platform = FlutterPlatform.named(written);
        if (platform == null) {
          throw FormatException(AiStrings.unknownPlatform(written, platforms));
        }
        return change(platform);
      },
    );
  }

  /// One word, as [fixSpelling] takes it: letters alone, none a
  /// capital after a lowercase one, which starts another word of a name.
  static final RegExp _oneWord = RegExp(
    r'^(?:\p{Lu}?\p{Ll}+|\p{Lu}+)$',
    unicode: true,
  );

  /// The tool correcting a misspelled word everywhere through
  /// [correct], both words in lowercase, as the correction then takes
  /// the case of each place it goes.
  AiSkill fixSpelling(SpellingCorrection correct) => AiSkill(
    name: AgentSkills.fixSpellingName,
    icon: '✏️',
    description: AiStrings.fixSpellingTool,
    parameters: {
      DataKeys.word: AiStrings.misspelledWordParameter,
      DataKeys.correction: AiStrings.correctionParameter,
    },
    changesProject: true,
    run: (args) async {
      String word(String name) {
        final written = args.required(name).trim();
        if (!_oneWord.hasMatch(written)) {
          throw FormatException(AiStrings.notOneWord(written));
        }
        return written.toLowerCase();
      }

      final misspelled = word(DataKeys.word);
      final correction = word(DataKeys.correction);
      final paths = ProjectPaths(_tools.projectPath);
      final changed = [
        for (final file in await correct(misspelled, correction))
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

  /// The tool renaming or moving a project file or folder, the imports
  /// naming it following it; null when the caller renames none.
  AiSkill? get renameFile {
    final renameFile = _hooks.renameFile;
    if (renameFile == null) return null;
    final files = _tools.files;
    return AiSkill(
      name: AgentSkills.renameName,
      icon: '🏷️',
      description: AiStrings.renameFileTool,
      parameters: {
        DataKeys.path: 'File or folder relative to the project root',
        DataKeys.newPath: 'Its new path, relative to the project root',
      },
      changesProject: true,
      run: (args) async {
        final from = files.resolve(args.required(DataKeys.path));
        final to = files.resolve(args.required(DataKeys.newPath));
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
  AiSkill? get renameSymbol {
    final renameSymbol = _hooks.renameSymbol;
    if (renameSymbol == null) return null;
    return AiSkill(
      name: AgentSkills.renameSymbolName,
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
        args.required(DataKeys.name),
        args.required(DataKeys.newName),
        path: switch (args[DataKeys.path]) {
          null => null,
          final path => ProjectPaths(
            _tools.projectPath,
          ).relativeOf(_tools.files.resolve('$path')),
        },
      ),
    );
  }

  /// The tool running one of the [ProjectCommand]s FIDE allows, such as
  /// `flutter pub upgrade`, in a project folder; null when the caller runs
  /// none.
  AiSkill? get command {
    final runCommand = _hooks.runCommand;
    if (runCommand == null) return null;
    return AiSkill(
      name: AgentSkills.commandName,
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
        ProjectCommand.parse(args.required('command')),
        _tools.files.resolve('${args['folder'] ?? ProjectPaths.wholeProject}'),
      ),
    );
  }

  /// The tool running one of FIDE's whole-project [fixes]; null when there
  /// are none or the caller runs none.
  AiSkill? quickFix(List<QuickFix> fixes) {
    final runQuickFix = _hooks.runQuickFix;
    if (runQuickFix == null || fixes.isEmpty) return null;
    return AiSkill(
      name: AgentSkills.quickFixName,
      icon: AgentSkills.quickFixIcon,
      description:
          'Has FIDE do a whole-project fix itself, faster and safer than '
          'editing files: ${[for (final fix in fixes) '${fix.name} ${fix.purpose}'].join('; ')}. '
          'Returns what it changed and what it left for you.',
      parameters: {
        DataKeys.name: 'One of ${fixes.map((fix) => fix.name).join(', ')}',
      },
      changesProject: true,
      run: (args) {
        final name = args.required(DataKeys.name);
        final fix = fixes.where((fix) => fix.name == name).firstOrNull;
        if (fix == null) throw FormatException('Unknown quick fix "$name"');
        return runQuickFix(fix);
      },
    );
  }
}
