part of 'code_edit_agent.dart';

/// The agent's tools reading what FIDE knows of the project beyond its
/// files: uses, problems, findings, changes and test runs.
class InsightSkills {
  /// Creates the skills reading [_insights] of the project whose files
  /// [_tools] reads.
  const InsightSkills(this._tools, this._insights);

  final AgentFileTools _tools;

  final AgentInsights _insights;

  /// The tool listing where the project uses a declaration, each use with
  /// the declaration holding it.
  AiSkill get references => AiSkill(
    name: 'find_references',
    icon: '🔗',
    description: AiStrings.findReferencesTool,
    parameters: {DataKeys.name: AiStrings.toolDeclarationParameter},
    run: (args) => _tools.project.findReferences(
      args.required(DataKeys.name),
      _insights.findReferences,
    ),
  );

  /// The tool telling what `dart analyze` finds in a file or folder.
  AiSkill get diagnostics => AiSkill(
    name: 'diagnostics',
    icon: '🩺',
    description: AiStrings.diagnosticsTool,
    parameters: {DataKeys.path: AiStrings.toolScopeParameter},
    run: (args) async {
      final path = _scopeOf(args);
      return AgentReports.diagnostics(
        await _insights.diagnostics(path),
        projectPath: _tools.projectPath,
        path: path,
      );
    },
  );

  /// The tool listing the problems of a kind FIDE's analyses find in the
  /// whole project.
  AiSkill get findings {
    final kinds = [
      for (final kind in FindingKind.values) '${kind.id} (${kind.about})',
    ].join(', ');
    return AiSkill(
      name: 'project_findings',
      icon: '🔎',
      description: AiStrings.projectFindingsTool,
      parameters: {DataKeys.kind: AiStrings.findingKindParameter(kinds)},
      run: (args) async {
        final written = args.required(DataKeys.kind);
        final kind = FindingKind.named(written);
        if (kind == null) {
          throw FormatException(AiStrings.unknownFindingKind(written, kinds));
        }
        return _tools.project.projectFindings(kind, _insights.findings);
      },
    );
  }

  /// The tool telling what changed in a file or folder since the last
  /// commit.
  AiSkill get gitChanges => AiSkill(
    name: 'git_changes',
    icon: '🕘',
    description: AiStrings.gitChangesTool,
    parameters: {DataKeys.path: AiStrings.toolScopeParameter},
    run: (args) async =>
        AgentReports.gitChanges(await _insights.gitChanges(_scopeOf(args))),
  );

  /// The tool running the tests of a file or folder.
  AiSkill get runTests => AiSkill(
    name: 'run_tests',
    icon: '🧪',
    description: AiStrings.runTestsTool,
    parameters: {
      DataKeys.path: 'Test file or folder, such as test/cart_test.dart',
    },
    run: (args) async =>
        AgentReports.testRun(await _insights.runTests(_scopeOf(args))),
  );

  /// The file or folder a topic tool's call names, relative to the
  /// project root, normalized, `.` for all of it.
  ///
  /// Throws a [FormatException] when it lies outside the project.
  String _scopeOf(Map<String, dynamic> arguments) =>
      ProjectPaths(_tools.projectPath)
          .relativeOf(_tools.files.resolve(arguments.required(DataKeys.path)));
}
