import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/coverage_test_examples.dart';
import 'package:fide/services/mirror_test.dart';
import 'package:fide/services/platform_guards.dart';
import 'package:fide/services/project_config_reader.dart';

/// All the local model needs to write the test of a coverage gap, found
/// by code, so it writes at once instead of searching and reading the
/// project a tool call at a time: the gap's code with the lines never run
/// marked, the project's types it uses, the test file as it is and the
/// import reaching the code.
class CoverageTestBrief {
  const CoverageTestBrief._({
    required this.testPath,
    required this.testContent,
    required this.libraryUri,
    required this.lines,
    required this.gapLines,
    required this.prompt,
  });

  /// What the test file added beside a mirror file whose `main` is no
  /// block ends with.
  static const String _besideSuffix = '_coverage_test.dart';

  /// Marks a line no test runs in the code the model reads.
  static const String notRunMark = '// NOT RUN';

  /// How the test imports the library holding the gap.
  final String libraryUri;

  /// The gap's lines a test can run on this computer, 1-based.
  final List<int> gapLines;

  /// [gapLines] and those of the other gaps asked for with it.
  final List<int> lines;

  /// What the model is asked.
  final String prompt;

  /// The test file's text as it is, an empty `main` when there is none.
  final String testContent;

  /// The absolute path of the test file the test goes to.
  final String testPath;

  /// The brief of [gap], in the project at [projectPath], for tests
  /// running on [operatingSystem], asking for the nearest of [others], the
  /// file's other gaps, too when the file is short, so code working
  /// together, such as saving and restoring, is tested together; reads the
  /// files synchronously, so run it with `Isolate.run`.
  static CoverageTestBrief of(
    String projectPath,
    CoverageGap gap, {
    required String operatingSystem,
    List<CoverageGap> others = const [],
  }) {
    final path = gap.location.path;
    final code = ProjectConfigReader.readIfExistsSync(path) ?? '';
    final unit = parseDart(code).unit;
    List<int> runnable(CoverageGap gap) {
      final unreachable = PlatformGuards.unreachable(
        unit,
        gap.lines,
        operatingSystem: operatingSystem,
      );
      return [
        for (final line in gap.lines)
          if (!unreachable.contains(line)) line,
      ];
    }

    int distance(CoverageGap other) =>
        (other.location.line - gap.location.line).abs();
    final gapLines = runnable(gap);
    final near = code.length > AppMetric.aiCoverageCodeChars
        ? const <CoverageGap>[]
        : ([
                for (final other in others)
                  if (runnable(other).isNotEmpty) other,
              ]..sort((a, b) => distance(a).compareTo(distance(b))))
              .take(AppMetric.aiCoverageOtherGaps)
              .toList();
    final lines = [...gapLines, for (final other in near) ...runnable(other)];
    final (path: testPath, content: testContent) = MirrorTest.of(
      projectPath,
      path,
      besideSuffix: _besideSuffix,
    );
    final packageName = ProjectConfigReader.packageNameIn(projectPath) ?? '';
    final library = switch (partOfUriIn(unit)) {
      final uri? => relativeFileOfUri(uri, from: path) ?? path,
      null => path,
    };
    final libraryUri = importUriOfFile(
      library,
      from: testPath,
      projectPath: projectPath,
      packageName: packageName,
    );
    final marked = _marked(code, lines);
    final used = _declarationsUsed(
      library: library,
      gapUnit: unit,
      gapLines: {
        gap.location.line,
        for (final other in near) other.location.line,
      },
      projectPath: projectPath,
      packageName: packageName,
    );
    final paths = ProjectPaths(projectPath);
    final entries = _entriesTo(unit, gap.location.line);
    return CoverageTestBrief._(
      testPath: testPath,
      testContent: testContent,
      libraryUri: libraryUri,
      lines: lines,
      gapLines: gapLines,
      prompt: AiStrings.aiCoverageTestRequest(
        name: gap.name,
        path: paths.relativeOf(path),
        libraryUri: libraryUri,
        code: _codeAround(marked, gap.location.line),
        types: [
          for (final (:uri, :code, :declaration) in used.values)
            if (typeNameOf(declaration) != null)
              '// $uri\n${_shell(code, declaration, isPublicOnly: true)}',
        ].join('\n\n').truncated(AppMetric.aiCoverageTypesChars),
        examples: CoverageTestExamples.of(
          projectPath,
          testPath: testPath,
          testContent: testContent,
          used: used.keys.toSet(),
          unit: unit,
          lines: lines,
          packageName: packageName,
          entries: {
            for (final name in entries.isEmpty ? [gap.name] : entries)
              name.split('.').last,
          },
        ),
        testPath: paths.relativeOf(testPath),
        tests: testContent.truncated(AppMetric.aiCoverageTestChars),
        mark: notRunMark,
        entries: entries,
        others: [for (final other in near) other.name],
      ),
    );
  }

  /// [code] with [lines], 1-based, ending with [notRunMark].
  static String _marked(String code, List<int> lines) {
    final marked = lines.toSet();
    return [
      for (final (index, line) in code.split('\n').indexed)
        marked.contains(index + 1) ? '$line $notRunMark' : line,
    ].join('\n');
  }

  /// [code], whole when it is short, else its imports, the declarations
  /// holding the one at the 1-based [line] or the public code reaching it
  /// first, those members whole, then the others without their bodies.
  static String _codeAround(String code, int line) {
    if (code.length <= AppMetric.aiCoverageCodeChars) return code;
    final unit = parseDart(code).unit;
    final whole = _reaching(unit, line);
    final (first, others) = (<String>[], <String>[]);
    for (final declaration in unit.declarations) {
      final holds =
          whole.contains(declaration) ||
          membersOf(declaration).any(whole.contains);
      (holds ? first : others).add(
        _shell(code, declaration, isWhole: whole.contains),
      );
    }
    return [
      for (final directive in unit.directives)
        code.substring(directive.offset, directive.end),
      ...first,
      ...others,
    ].join('\n').truncated(AppMetric.aiCoverageCodeChars);
  }

  /// The public functions and members of [unit] a test reaches the
  /// private one at the 1-based [line] through; none when it is public.
  static List<String> _entriesTo(CompilationUnit unit, int line) {
    final reaching = _reaching(unit, line);
    if (reaching.length <= 1) return const [];
    return [
      for (final declaration in unit.declarations)
        for (final (node, name) in [
          (declaration as AnnotatedNode, nameOf(declaration) ?? ''),
          for (final member in membersOf(declaration))
            if (member case MethodDeclaration(:final name))
              (member, '${nameOf(declaration)}.${name.lexeme}'),
        ])
          if (reaching.contains(node) &&
              !name.split('.').any(Identifier.isPrivateName))
            name,
    ];
  }

  /// The function or member of [unit] at the 1-based [line] and, as a test
  /// can't name private code, those naming it while it is private, up to
  /// public ones.
  static Set<AnnotatedNode> _reaching(CompilationUnit unit, int line) {
    final callables = <AnnotatedNode, String>{
      for (final declaration in unit.declarations)
        if (membersOf(declaration) case final members when members.isNotEmpty)
          for (final member in members)
            member: switch (member) {
              MethodDeclaration(:final name) => name.lexeme,
              _ => nameOf(declaration) ?? '',
            }
        else
          declaration: nameOf(declaration) ?? '',
    };
    final found = {
      for (final node in callables.keys)
        if (unit.lineInfo.lineAt(node.offset) <= line &&
            line <= unit.lineInfo.lineAt(node.end))
          node,
    };
    final pending = [...found];
    while (pending.isNotEmpty) {
      final name = callables[pending.removeLast()]!;
      if (!Identifier.isPrivateName(name)) continue;
      for (final node in callables.keys) {
        if (!found.contains(node) &&
            identifierTokens(node).any((token) => token.lexeme == name)) {
          found.add(node);
          pending.add(node);
        }
      }
    }
    return found;
  }

  /// [declaration] of [code] without the bodies of its functions, but
  /// those [isWhole] keeps, nor its documentation; [isPublicOnly] leaves
  /// out its private members, which a test can't use.
  static String _shell(
    String code,
    CompilationUnitMember declaration, {
    bool Function(AstNode node)? isWhole,
    bool isPublicOnly = false,
  }) {
    bool whole(AstNode node) => isWhole?.call(node) ?? false;
    String textOf(AnnotatedNode node, FunctionBody? body) {
      final start = node.firstTokenAfterCommentAndMetadata.offset;
      if (body == null || body is EmptyFunctionBody || whole(node)) {
        return code.substring(start, node.end);
      }
      return '${code.substring(start, body.offset).trimRight()};';
    }

    final members = membersOf(declaration);
    if (declaration is EnumDeclaration || members.isEmpty) {
      return textOf(declaration, switch (declaration) {
        FunctionDeclaration(:final functionExpression) =>
          functionExpression.body,
        _ => null,
      });
    }
    final start = declaration.firstTokenAfterCommentAndMetadata.offset;
    final header = code.substring(start, _bodyStartOf(members.first)).trim();
    return [
      header,
      for (final member in members)
        if (!isPublicOnly || !_isPrivate(member))
          '  ${textOf(member, switch (member) {
            MethodDeclaration(:final body) => body,
            ConstructorDeclaration(:final body) => body,
            _ => null,
          })}',
      '}',
    ].join('\n');
  }

  /// Whether [member] can't be used from another file.
  static bool _isPrivate(ClassMember member) =>
      Identifier.isPrivateName(switch (member) {
        MethodDeclaration(:final name) => name.lexeme,
        ConstructorDeclaration(:final name) => name?.lexeme ?? '',
        FieldDeclaration(:final fields) => fields.variables.first.name.lexeme,
        _ => '',
      });

  /// The offset after the brace opening the body [first], its first
  /// member, is in: the token before its annotations, else its first one
  /// past its documentation.
  static int _bodyStartOf(ClassMember first) =>
      (first.metadata.firstOrNull?.beginToken ??
              first.firstTokenAfterCommentAndMetadata)
          .previous!
          .end;

  /// The declarations the project's files [library] imports, or those they
  /// export, make of the names the gaps at [gapLines] of [gapUnit] and the
  /// classes around them use: by name, each with the URI importing it and
  /// its file's code.
  static Map<String, _Used> _declarationsUsed({
    required String library,
    required CompilationUnit gapUnit,
    required Set<int> gapLines,
    required String projectPath,
    required String packageName,
  }) {
    final names = {
      for (final declaration in gapUnit.declarations)
        if (gapLines.any(
          (line) =>
              gapUnit.lineInfo.lineAt(declaration.offset) <= line &&
              line <= gapUnit.lineInfo.lineAt(declaration.end),
        ))
          for (final token in identifierTokens(declaration)) token.lexeme,
    };
    final used = <String, _Used>{};
    final read = <String>{library};
    void readFrom<T extends NamespaceDirective>(
      String path,
      CompilationUnit unit,
      String? importUri,
    ) {
      for (final directive in unit.directives.whereType<T>()) {
        final written = directive.uri.stringValue ?? '';
        final file = projectFileOfUri(
          written,
          from: path,
          projectPath: projectPath,
          packageName: packageName,
        );
        if (file == null || !read.add(file)) continue;
        final code = ProjectConfigReader.readIfExistsSync(file);
        if (code == null) continue;
        final fileUnit = parseDart(code).unit;
        final uri = importUri ?? written;
        for (final declaration in fileUnit.declarations) {
          final name = nameOf(declaration);
          if (name == null || !names.contains(name)) continue;
          used[name] ??= (uri: uri, code: code, declaration: declaration);
        }
        readFrom<ExportDirective>(file, fileUnit, uri);
      }
    }

    final libraryCode = ProjectConfigReader.readIfExistsSync(library) ?? '';
    readFrom<ImportDirective>(library, parseDart(libraryCode).unit, null);
    return used;
  }
}

/// A declaration a gap uses: the URI importing it, its file's code and
/// itself.
typedef _Used = ({String uri, String code, CompilationUnitMember declaration});
