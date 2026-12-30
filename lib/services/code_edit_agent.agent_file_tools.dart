part of 'code_edit_agent.dart';

/// What the agent's tools read of the project's files: listing, searching,
/// reading and outlining them; [edits] changes them and [project] reports
/// on them all.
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

  /// Sets a type's members apart from it in [outlineFile]'s lines.
  static const String _outlineIndent = '  ';

  /// What a question may search for.
  final SearchScope scope = SearchScope();

  /// Creates the tools working on [files].
  AgentFileTools(this.files, this.hooks);

  /// The tools changing the files.
  late final AgentFileEdits edits = AgentFileEdits(this);

  /// The tools reporting on the whole project.
  late final AgentProjectTools project = AgentProjectTools(this);

  /// Root of the project the model may read and edit.
  String get projectPath => files.root;

  /// The path relative to [projectPath], normalized (`.` for all of it),
  /// of the file or folder the model names [written].
  ///
  /// Throws a [FormatException] when it lies outside the project.
  String relativeOf(String written) =>
      ProjectPaths(projectPath).relativeOf(files.resolve(written));

  /// Files under [folder] (relative to [projectPath]), one relative path
  /// per line, at most [AppMetric.aiMaxListedFiles] of them.
  Future<String> listFiles(String folder) async {
    final listed = await files.list(folder, limit: AppMetric.aiMaxListedFiles);
    for (final path in listed) {
      scope.add(path);
    }
    return listed.join('\n');
  }

  /// The lines of the project's files holding [text], one `path:line:
  /// text` per line, at most [AppMetric.aiSearchMaxResults] of them.
  Future<String> search(String text) async {
    if (!scope.allows(text)) {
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
    scope.filesRead.add(path);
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
      final lines = await linesOf(path) ?? const <String>[];
      final first = declaration.line <= lines.length
          ? lines[declaration.line - 1].trim()
          : '';
      found.add(
        '${source.span}: '
        '${declaration.kind.label} ${declaration.qualifiedName}: '
        '${first.truncated(AppMetric.aiSearchLineChars)}',
      );
      scope.add(path);
    }
    if (found.isEmpty) {
      return AiStrings.noDeclarationOf(name, AiStrings.projectDartCode);
    }
    scope.add(name);
    return found.join('\n');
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
    declarations.map((declaration) => declaration.name).forEach(scope.add);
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
      final lines = contents[path] ??= await linesOf(path);
      final number = int.parse(match.namedGroup('line')!);
      if (lines != null && number >= 1 && number <= lines.length) {
        annotated.add('    $number | ${lines[number - 1].trim()}');
      }
    }
    return annotated.join('\n');
  }

  /// The project files [errors] name a line of, each once, in their order.
  Set<String> filesNamedIn(String errors) => {
    for (final match in _errorLocation.allMatches(errors))
      match.namedGroup(DataKeys.path)!,
  };

  /// The lines of the project file at [path], or null when it can't be
  /// read.
  Future<List<String>?> linesOf(String path) async {
    try {
      return const LineSplitter().convert(await files.read(path));
    } on Exception catch (e) {
      _logger.fine('Could not read $path', e);
      return null;
    }
  }
}
