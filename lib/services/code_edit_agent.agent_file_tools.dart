part of 'code_edit_agent.dart';

/// What the agent's tools do to the project's files: listing, searching,
/// reading and editing them, each answering with what the model would
/// otherwise read the file again for.
class AgentFileTools {
  /// Logs the files the tools can't read where nothing else tells.
  static final Logger _logger = Logger('AgentFileTools');

  /// Where a build or analyzer error points: a Dart file and a line.
  static final RegExp _errorLocation = RegExp(
    r'(?<path>[^\s:]+\.dart):(?<line>\d+)',
  );

  /// The project files the model may list, search, read and edit.
  final ProjectFileStore files;

  /// What the tools call as they write.
  final CodeEditHooks hooks;

  /// Where a version follows a package's name, as in `dotted_border:
  /// 3.1.0`, pasted from pubspec.yaml.
  static final RegExp _versionStart = RegExp(r'[:\s]');

  /// Sets a type's members apart from it in [outlineFile]'s lines.
  static const String _outlineIndent = '  ';

  /// Files read, by path, since [restrictSearch].
  final Set<String> filesRead = {};

  /// Words a question's answer may search for, lowercase: those of the
  /// question and of the names listed; null when a search is unrestricted,
  /// as an edit's is. A local model otherwise searches for misspellings it
  /// guesses from memory, which find nothing in the project.
  List<String>? _searchTerms;

  /// Creates the tools working on [files].
  AgentFileTools(this.files, this.hooks);

  /// Root of the project the model may read and edit.
  String get projectPath => files.root;

  /// Restricts [search] to the words of [question] and of the names listed
  /// from now on, and forgets the files read, until [unrestrictSearch].
  void restrictSearch(String question) {
    filesRead.clear();
    _searchTerms = [];
    _addSearchTerms(question);
  }

  /// Lets [search] look for any text again.
  void unrestrictSearch() => _searchTerms = null;

  /// Files under [folder] (relative to [projectPath]), one relative path
  /// per line, at most [AppMetric.aiMaxListedFiles] of them.
  Future<String> listFiles(String folder) async {
    final listed = await files.list(folder, limit: AppMetric.aiMaxListedFiles);
    for (final path in listed) {
      _addSearchTerms(path);
    }
    return listed.join('\n');
  }

  /// The lines of the project's files holding [text], one `path:line:
  /// text` per line, at most [AppMetric.aiSearchMaxResults] of them.
  Future<String> search(String text) async {
    final terms = _searchTerms;
    final lowered = text.toLowerCase();
    if (terms != null && !terms.any((term) => term.contains(lowered))) {
      return 'Not searched: "$text" is not in your question or in the file '
          'names listed. Search only for words from those, such as a file '
          'name you listed.';
    }
    final found = await files.search(text, limit: AppMetric.aiSearchMaxResults);
    return found.isEmpty
        ? 'No match for "$text". Search takes plain text, not a pattern: '
              'try a shorter part of it.'
        : found.join('\n');
  }

  /// The content of [path], whole when it fits in
  /// [AppMetric.aiReadFileChars]; else the lines from [startLine] (from 1)
  /// that fit, cut at a line end, then a note saying how to read on.
  Future<String> readFile(String path, {int startLine = 1}) async {
    final content = await files.read(path);
    filesRead.add(path);
    if (startLine <= 1 && content.length <= AppMetric.aiReadFileChars) {
      return content;
    }
    final lines = const LineSplitter().convert(content);
    final first = (startLine - 1).clamp(0, lines.length);
    final shown = StringBuffer();
    var end = first;
    while (end < lines.length &&
        (end == first ||
            shown.length + lines[end].length < AppMetric.aiReadFileChars)) {
      shown.writeln(lines[end].truncated(AppMetric.aiReadFileChars));
      end++;
    }
    final more = end < lines.length
        ? ' Call read_file with start_line ${end + 1} to read on.'
        : '';
    return '$shown[Lines ${first + 1} to $end of ${lines.length}.$more]';
  }

  /// Where the project's hand-written Dart code declares [written], a
  /// name or `Type.member`: one `path:line-end: kind name: first line`
  /// per declaration, at most [AppMetric.aiSearchMaxResults] of them.
  /// Searching for a class's name, qwen3-coder and MiMo named a file
  /// using it, not the one declaring it.
  Future<String> findDeclaration(String written) async {
    final name = written.trim();
    final found = <String>[];
    for (final source in (await DeclarationFinder(
      files,
    ).find(name)).take(AppMetric.aiSearchMaxResults)) {
      final SourceDeclaration(:path, :declaration) = source;
      final lines = await _linesOf(path) ?? const <String>[];
      final first = declaration.line <= lines.length
          ? lines[declaration.line - 1].trim()
          : '';
      found.add(
        '${source.span}: '
        '${declaration.kind.label} ${declaration.qualifiedName}: '
        '${first.truncated(AppMetric.aiSearchLineChars)}',
      );
      _addSearchTerms(path);
    }
    if (found.isEmpty) {
      return AiStrings.noDeclarationOf(name, AiStrings.projectDartCode);
    }
    _addSearchTerms(name);
    return found.join('\n');
  }

  /// Where the project uses the declaration of [name], a name or
  /// `Type.member`, each use with the declaration holding it, resolved by
  /// [find] ([DeclarationUses.describe]); a question may then search for
  /// what it lists.
  Future<String> findReferences(String name, UsesFinder find) async {
    final found = await DeclarationUses(files, find).describe(name);
    const LineSplitter().convert(found).forEach(_addSearchTerms);
    return found;
  }

  /// The declarations of the Dart file at [path], each on a line as
  /// `line-end: kind name`, its types' members indented under them, so the
  /// model reads only the lines it needs, at most
  /// [AppMetric.aiReadFileChars] of them.
  ///
  /// Throws a [FormatException] when [path] is no Dart file.
  Future<String> outlineFile(String path) async {
    if (!isDartPath(path)) {
      throw FormatException('$path is no Dart file: read it with read_file.');
    }
    final content = await files.read(path);
    final declarations = CodeDeclarations.of(content);
    final lines = const LineSplitter()
        .convert(content)
        .length
        .count(AppStrings.lineNoun);
    declarations
        .map((declaration) => declaration.name)
        .forEach(_addSearchTerms);
    if (declarations.isEmpty) {
      return '$path declares nothing ($lines).';
    }
    return [
      '$path, $lines; read a part with read_file and start_line:',
      for (final declaration in declarations)
        '${declaration.line}-${declaration.endLine}: '
            '${declaration.container == null ? '' : _outlineIndent}'
            '${declaration.kind.label} ${declaration.name}',
    ].join('\n').truncated(AppMetric.aiReadFileChars);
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
    final paths = await files.dartFilesUnder(folder);
    final contents = {for (final path in paths) path: await files.read(path)};
    final filter = nameHolds?.trim().toLowerCase();
    final found = await _declarationsIn(contents, kind, filter);
    if (found.isEmpty) {
      return 'No declaration of kind "$kind"'
          '${filter == null ? '' : ' holding "$filter"'} under $folder, '
          'in ${paths.length.count(AppStrings.fileNoun)}.';
    }
    _addSearchTerms(folder);
    List<SourceDeclaration> top(int Function(SourceDeclaration) measure) {
      final ranked = [...found]
        ..sort((a, b) => measure(b).compareTo(measure(a)));
      final listed = ranked.take(AppMetric.aiDeclarationsListed).toList();
      for (final entry in listed) {
        _addSearchTerms(entry.declaration.name);
        _addSearchTerms(entry.path);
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
    final root = projectPath;
    final usage = await Isolate.run(
      () => const PackageUsageAnalyzer().analyze(root, name),
    );
    if (usage == null) {
      throw FormatException(
        '$name is not a package the project resolves: check its name in '
        'pubspec.yaml.',
      );
    }
    _addSearchTerms(name);
    usage.names.map((use) => use.name).forEach(_addSearchTerms);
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
    const LineSplitter().convert(found).forEach(_addSearchTerms);
    return (await withSourceLines(found)).truncated(AppMetric.aiFindingsChars);
  }

  /// What the Dart file at [path] imports of the project, the files
  /// depending on it, directly and through others, and the tests reaching
  /// it ([AgentReports.fileDependencies]), generated code followed too, off
  /// the UI thread as every Dart file is read; a question may then search
  /// for the files it lists.
  ///
  /// Throws a [FormatException] when [path] is no Dart file of the project.
  Future<String> fileDependencies(String path) async {
    final root = projectPath;
    final file = ProjectPaths(root).relativeOf(files.resolve(path));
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
    ].forEach(_addSearchTerms);
    return AgentReports.fileDependencies(found);
  }

  /// Replaces the single occurrence of [oldText] in [path] with
  /// [newText], or every one when [all], and answers with the lines it
  /// changed.
  ///
  /// Throws a [FormatException] when [oldText] is missing or, unless
  /// [all], not unique, showing where it, or its first line, is, so the
  /// model can retry without reading the file.
  Future<String> replaceInFile(
    String path,
    String oldText,
    String newText, {
    bool all = false,
  }) async {
    final content = await files.readToEdit(path);
    final starts = oldText.isEmpty
        ? const <int>[]
        : [for (final match in oldText.allMatches(content)) match.start];
    if (starts.isEmpty) {
      throw FormatException(
        _nearMatches(content, oldText, 'old_text not found in $path. '),
      );
    }
    if (starts.length > 1 && !all) {
      final excerpts = _FileExcerpts(content);
      throw FormatException(
        _FileExcerpts.joinedWithin(
          'old_text occurs ${starts.length} times in $path: include more of '
          'the lines around the one to change, or set replace_all to '
          'true to change them all.\n',
          starts.map((start) => excerpts.of(start, start + oldText.length)),
        ),
      );
    }
    if (all) {
      final saved = await write(path, content.replaceAll(oldText, newText));
      return '$saved Replaced ${starts.length.count(AppStrings.occurrenceNoun)}.';
    }
    final start = starts.single;
    final replaced = content.replaceRange(
      start,
      start + oldText.length,
      newText,
    );
    final saved = await write(path, replaced);
    return '$saved Now '
            '${_FileExcerpts(replaced).of(start, start + newText.length)}'
        .truncated(AppMetric.aiReadFileChars);
  }

  /// Writes [content] to the project file at [path] and runs
  /// [CodeEditHooks.onFileWritten] with its absolute path.
  Future<String> write(String path, String content) async {
    await files.write(path, content);
    final absolute = files.resolve(path);
    await hooks.onFileWritten(absolute);
    return 'Saved ${ProjectPaths(projectPath).relativeOf(absolute)}.';
  }

  /// [errors] with each line naming a project file and line, as
  /// `lib/a.dart:12: …` or `lib/a.dart:12:5: Error: …`, followed by that
  /// line of code, so the model needn't read the file to find it.
  Future<String> withSourceLines(String errors) async {
    final contents = <String, List<String>?>{};
    final annotated = <String>[];
    for (final error in const LineSplitter().convert(errors)) {
      annotated.add(error);
      final match = _errorLocation.firstMatch(error);
      if (match == null) continue;
      final path = match.namedGroup(DataKeys.path)!;
      final lines = contents[path] ??= await _linesOf(path);
      final number = int.parse(match.namedGroup('line')!);
      if (lines != null && number >= 1 && number <= lines.length) {
        annotated.add('    $number | ${lines[number - 1].trim()}');
      }
    }
    return annotated.join('\n');
  }

  /// The project file that [content], written to the new file [path],
  /// would copy, when files can be renamed; null when there is none.
  /// Asked to rename a file, MiMo wrote a copy of it and edited the
  /// imports by hand, though the rename tool said never to.
  Future<String?> copiedFrom(String path, String content) async {
    final copy = const LineSplitter().convert(content).join('\n').trim();
    if (hooks.renameFile == null ||
        copy.isEmpty ||
        await _linesOf(path) != null) {
      return null;
    }
    // Its longest line, which few other files hold
    final probe = const LineSplitter()
        .convert(copy)
        .map((line) => line.trim())
        .reduce(
          (longest, line) => line.length > longest.length ? line : longest,
        );
    final found = await files.search(
      probe,
      limit: AppMetric.aiSearchMaxResults,
    );
    for (final candidate in {
      for (final line in found) line.substring(0, line.indexOf(':')),
    }) {
      if ((await _linesOf(candidate))?.join('\n').trim() == copy) {
        return candidate;
      }
    }
    return null;
  }

  /// Adds the words of [text] to [_searchTerms], when restricted.
  void _addSearchTerms(String text) {
    final terms = _searchTerms;
    if (terms == null) return;
    terms.add(text.toLowerCase());
    terms.addAll(
      text
          .toLowerCase()
          .split(RegExp(r'[^a-z0-9]+'))
          .where((word) => word.length >= AppMetric.aiSearchTermMinChars),
    );
  }

  /// The lines of the project file at [path], or null when it can't be
  /// read.
  Future<List<String>?> _linesOf(String path) async {
    try {
      return const LineSplitter().convert(await files.read(path));
    } on Exception catch (e) {
      _logger.fine('Could not read $path', e);
      return null;
    }
  }

  /// [heading], then where the first line of [oldText], which [content]
  /// doesn't hold as is, appears once indentation is set aside: most
  /// often the model mistyped the whitespace; nothing more when it
  /// appears nowhere either. Cut to [AppMetric.aiEditHintChars], only the
  /// places that fit read: `}` can be on hundreds of lines.
  static String _nearMatches(String content, String oldText, String heading) {
    final first = const LineSplitter()
        .convert(oldText)
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
    if (first.isEmpty) return heading.truncated(AppMetric.aiEditHintChars);
    final matches = first.allMatches(content);
    if (matches.isEmpty) {
      return '${heading}Read the file to copy the text exactly.'.truncated(
        AppMetric.aiEditHintChars,
      );
    }
    final excerpts = _FileExcerpts(content);
    return _FileExcerpts.joinedWithin(
      '${heading}Its first line is in these lines; copy old_text from them '
      'exactly, whitespace included:\n',
      matches.map((match) => excerpts.of(match.start, match.end)),
    );
  }
}

/// Excerpts of a file's text around offsets, its lines split and its line
/// breaks found once however many excerpts are taken.
class _FileExcerpts {
  /// Creates the excerpts of [_content].
  _FileExcerpts(this._content)
    : _lines = const LineSplitter().convert(_content);

  /// The text excerpted.
  final String _content;

  /// Its lines.
  final List<String> _lines;

  /// Where its lines start, after each line break as
  /// [TextOffsets.positionOf] counts them.
  late final LineInfo _lineStarts = LineInfo([
    0,
    for (
      var at = _content.indexOf(TextOffsets.newline);
      at != -1;
      at = _content.indexOf(TextOffsets.newline, at + 1)
    )
      at + TextOffsets.newline.length,
  ]);

  /// [heading] then [parts], each on its own line, cut to
  /// [AppMetric.aiEditHintChars] as [TextTruncation.truncated] cuts it,
  /// the parts past the cut never taken.
  static String joinedWithin(String heading, Iterable<String> parts) {
    final text = StringBuffer(heading);
    var separator = '';
    for (final part in parts) {
      if (text.length > AppMetric.aiEditHintChars) break;
      text
        ..write(separator)
        ..write(part);
      separator = TextOffsets.newline;
    }
    return text.toString().truncated(AppMetric.aiEditHintChars);
  }

  /// The lines from the one holding [start] to the one holding [end], with
  /// [AppMetric.aiEditContextLines] more on each side, exactly as the file
  /// has them, under a heading numbering them from 1: what an edit made,
  /// or where a text is, so the model needn't read the file to see it.
  String of(int start, int end) {
    final first = (_lineOf(start) - AppMetric.aiEditContextLines).clamp(
      0,
      _lines.length,
    );
    final last = (_lineOf(end) + AppMetric.aiEditContextLines + 1).clamp(
      first,
      _lines.length,
    );
    return 'lines ${first + 1} to $last:\n'
        '${_lines.sublist(first, last).join('\n')}';
  }

  /// The 0-based line of [offset]: how many line breaks come before it.
  int _lineOf(int offset) =>
      _lineStarts.lineAt(offset.clamp(0, _content.length)) - 1;
}
