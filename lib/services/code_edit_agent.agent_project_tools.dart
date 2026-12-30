part of 'code_edit_agent.dart';

/// What the agent's tools report on the whole project, read by code, as no
/// model reads every file: its declarations, their uses, its packages, what
/// FIDE's analyses find and what depends on what. A question may then
/// search for the names they list.
class AgentProjectTools {
  /// Creates the reports on the project whose files [_read] reads.
  const AgentProjectTools(this._read);

  /// Where a version follows a package's name, as in `dotted_border:
  /// 3.1.0`, pasted from pubspec.yaml.
  static final RegExp _versionStart = RegExp(r'[:\s]');

  final AgentFileTools _read;

  /// Where the project uses the declaration of [name], a name or
  /// `Type.member`, each use with the declaration holding it, resolved by
  /// [find] ([DeclarationUses.describe]); a question may then search for
  /// what it lists.
  Future<String> findReferences(String name, UsesFinder find) async {
    final found = await DeclarationUses(_read.files, find).describe(name);
    const LineSplitter().convert(found).forEach(_read.scope.add);
    return found;
  }

  /// The declarations of the hand-written Dart code under [folder] whose
  /// kind [CodeDeclarationKind.matches] [kind] and whose name holds
  /// [nameHolds], whatever its case, when given: how many by kind, then
  /// the [AppMetric.aiDeclarationsListed] with the longest names and those
  /// with the most lines, each with where it is. Asked for the longest
  /// function name, gemma4 listed the files, then said it could not tell
  /// from their names: no tool could read every declaration.
  ///
  /// Throws a [FormatException] for a kind nothing matches.
  Future<String> projectDeclarations(
    String kind, {
    String folder = ProjectPaths.libFolder,
    String? nameHolds,
  }) async {
    if (!CodeDeclarationKind.values.any((known) => known.matches(kind))) {
      throw FormatException(
        'Unknown kind "$kind": use ${CodeDeclarationKind.any}, '
        '${{for (final known in CodeDeclarationKind.values) ?known.group, for (final known in CodeDeclarationKind.values) known.label}.join(', ')}.',
      );
    }
    final paths = await _read.files.dartFilesUnder(folder);
    final contents = {
      for (final path in paths) path: await _read.files.read(path),
    };
    final filter = nameHolds?.trim().toLowerCase();
    final found = await _declarationsIn(contents, kind, filter);
    if (found.isEmpty) {
      return 'No declaration of kind "$kind"'
          '${filter == null ? '' : ' holding "$filter"'} under $folder, '
          'in ${paths.length.count(AppStrings.fileNoun)}.';
    }
    _read.scope.add(folder);
    List<SourceDeclaration> top(int Function(SourceDeclaration) measure) {
      final ranked = [...found]
        ..sort((a, b) => measure(b).compareTo(measure(a)));
      final listed = ranked.take(AppMetric.aiDeclarationsListed).toList();
      for (final entry in listed) {
        _read.scope.add(entry.declaration.name);
        _read.scope.add(entry.path);
      }
      return listed;
    }

    final byKind = <CodeDeclarationKind, int>{};
    for (final entry in found) {
      byKind.update(
        entry.declaration.kind,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    return [
      '${found.length.count(AppStrings.declarationNoun)} of kind "$kind" '
          'under $folder, in ${paths.length.count(AppStrings.fileNoun)}: '
          '${[for (final MapEntry(key: kind, value: count) in byKind.entries) kind.counted(count)].join(', ')}.',
      'Longest names:',
      for (final entry in top((entry) => entry.declaration.name.length))
        '- ${entry.declaration.qualifiedName} (${entry.declaration.kind.label}, '
            '${entry.declaration.name.length} characters): '
            '${entry.place}',
      'Most lines:',
      for (final entry in top((entry) => entry.declaration.lineCount))
        '- ${entry.declaration.qualifiedName} (${entry.declaration.kind.label}, '
            '${entry.declaration.lineCount.count(AppStrings.lineNoun)}): '
            '${entry.span}',
    ].join('\n').truncated(AppMetric.aiReadFileChars);
  }

  /// The declarations of [contents], Dart code by path, whose kind
  /// matches [kind] and whose lowercase name holds [filter] when given,
  /// parsed on a background isolate; static, so the isolate is sent
  /// nothing of the agent, whose hooks can't cross isolates.
  static Future<List<SourceDeclaration>> _declarationsIn(
    Map<String, String> contents,
    String kind,
    String? filter,
  ) => Isolate.run(
    () => [
      for (final MapEntry(key: path, value: content) in contents.entries)
        for (final declaration in CodeDeclarations.of(content))
          if (declaration.kind.matches(kind) &&
              (filter == null ||
                  declaration.name.toLowerCase().contains(filter)))
            SourceDeclaration(path, declaration),
    ],
  );

  /// How much the project uses [package], a name as pubspec.yaml lists
  /// it (a version after it dropped) or a `package:` URI of its: the files importing it, each name
  /// they use and where, and the declarations of the package those
  /// reach, with their lengths, so the model can tell how much rewriting
  /// it would take.
  ///
  /// Throws a [FormatException] when `pub get` didn't resolve it.
  Future<String> packageUsage(String package) async {
    final written = package.trim();
    final name = packageOfUri(written) ?? written.split(_versionStart).first;
    final root = _read.projectPath;
    final usage = await Isolate.run(
      () => const PackageUsageAnalyzer().analyze(root, name),
    );
    if (usage == null) {
      throw FormatException(
        '$name is not a package the project resolves: check its name in '
        'pubspec.yaml.',
      );
    }
    _read.scope.add(name);
    usage.names.map((use) => use.name).forEach(_read.scope.add);
    if (usage.isUnused) return '${AppStrings.noFileImportsIt}: $name.';
    String places(List<SourceLocation> found) => AgentReports.listed([
      for (final place in found) place.shownIn(root),
    ], AppMetric.aiPackageUsagePlaces).join(', ');
    return [
      '$name is imported by ${usage.files.length.count(AppStrings.fileNoun)}, '
          'which use ${usage.names.length} of the '
          '${usage.exportedNames.count(AppStrings.nameNoun)} it exports. '
          'Those reach ${usage.reachedLines} of its '
          '${usage.totalLines.count(AppStrings.lineNoun)} of Dart.',
      'Names used, and where:',
      for (final use in usage.names) '- ${use.name}: ${places(use.places)}',
      'Its declarations they reach, with their lines:',
      for (final declaration in usage.reached.take(
        AppMetric.aiSearchMaxResults,
      ))
        '- ${declaration.name} '
            '(${ProjectPaths(usage.root).relativeOf(declaration.location.path)}, '
            '${declaration.lines.count(AppStrings.lineNoun)})',
    ].join('\n').truncated(AppMetric.aiReadFileChars);
  }

  /// The problems of [kind] FIDE's analyses find in the project, as [find]
  /// reads them ([AgentReports.findings]), each followed by its line of
  /// code, cut to [AppMetric.aiFindingsChars]; a question may then search
  /// for what it lists. A bare name reads as a word: told
  /// `remove: lib/cart.dart:11`, qwen3-coder wrote of a method marked for
  /// removal, never naming `Cart.remove`.
  Future<String> projectFindings(
    FindingKind kind,
    Future<List<QualityIssue>> Function(FindingKind kind) find,
  ) async {
    final found = AgentReports.findings(kind, await find(kind));
    const LineSplitter().convert(found).forEach(_read.scope.add);
    return (await _read.withSourceLines(found))
        .truncated(AppMetric.aiFindingsChars);
  }

  /// What the Dart file at [path] imports of the project, the files
  /// depending on it, directly and through others, and the tests reaching
  /// it ([AgentReports.fileDependencies]), generated code followed too, off
  /// the UI thread as every Dart file is read; a question may then search
  /// for the files it lists.
  ///
  /// Throws a [FormatException] when [path] is no Dart file of the project.
  Future<String> fileDependencies(String path) async {
    final root = _read.projectPath;
    final file = ProjectPaths(root).relativeOf(_read.files.resolve(path));
    final found = await Isolate.run(
      () => FileDependencies.of(ImportGraphReader.readSync(root), file),
    );
    if (found == null) {
      throw FormatException(AiStrings.noDartFileAt(file));
    }
    [
      file,
      ...found.imports,
      ...found.importers,
      ...found.indirect,
      ...found.tests,
    ].forEach(_read.scope.add);
    return AgentReports.fileDependencies(found);
  }
}
