part of 'code_edit_agent.dart';

/// The agent's tools reading the project's files and declarations.
class ReadingSkills {
  /// Creates the skills reading through [_tools].
  ReadingSkills(this._tools);

  final AgentFileTools _tools;

  /// The tools reading the project.
  late final List<AiSkill> always = [
    AiSkill(
      name: 'list_files',
      icon: '📂',
      description: 'Lists the files under a project folder, recursively.',
      parameters: {
        DataKeys.path: 'Folder relative to the project root, or "."',
      },
      run: (args) => _tools.listFiles(args.required(DataKeys.path)),
    ),
    AiSkill(
      name: 'search',
      icon: '🔍',
      description: AiStrings.searchTool,
      parameters: {'text': 'Text to find, such as a class or method name'},
      run: (args) => _tools.search(args.required(DataKeys.text)),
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
        args.required(DataKeys.path),
        startLine: int.tryParse('${args['start_line']}') ?? 1,
      ),
    ),
    AiSkill(
      name: 'outline_file',
      icon: '🗂️',
      description: AiStrings.outlineFileTool,
      parameters: {DataKeys.path: AiStrings.toolDartFileParameter},
      run: (args) => _tools.outlineFile(args.required(DataKeys.path)),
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
      run: (args) => _tools.project.projectDeclarations(
        args.required(DataKeys.kind),
        folder: '${args['folder'] ?? ProjectPaths.libFolder}',
        nameHolds: args['name_contains']?.toString(),
      ),
    ),
    AiSkill(
      name: 'package_usage',
      icon: '📦',
      description: AiStrings.packageUsageTool,
      parameters: {'package': 'Package name, as pubspec.yaml lists it'},
      run: (args) => _tools.project.packageUsage(args.required('package')),
    ),
  ];

  /// The tools reading the project that only a change gets, its request
  /// naming what to change: offered find_declaration, gemma4 failed
  /// "Which class runs dart analyze?" 7 times in 8, most often answering
  /// without a search, against 3 in 8 without it.
  late final List<AiSkill> forEdits = [
    AiSkill(
      name: 'find_declaration',
      icon: '🎯',
      description: AiStrings.findDeclarationTool,
      parameters: {DataKeys.name: AiStrings.toolDeclarationParameter},
      run: (args) => _tools.findDeclaration(args.required(DataKeys.name)),
    ),
  ];

  /// The tool listing what a Dart file depends on and what depends on it.
  late final AiSkill fileDependencies = AiSkill(
    name: 'file_dependencies',
    icon: '🕸️',
    description: AiStrings.fileDependenciesTool,
    parameters: {DataKeys.path: AiStrings.toolDartFileParameter},
    run: (args) =>
        _tools.project.fileDependencies(args.required(DataKeys.path)),
  );
}
