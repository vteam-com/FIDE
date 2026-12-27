import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/coverage_test_draft.dart';
import 'package:fide/services/mirror_test.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/project_config_reader.dart';

/// Finds the project's tests showing the model how to build and check what
/// a coverage gap's code uses.
abstract final class CoverageTestExamples {
  /// Packages every widget test already uses, which tell nothing.
  static const Set<String> _commonPackages = {'flutter', 'flutter_test'};

  /// The fewest tests of the project at [projectPath] showing what
  /// [testContent], that of [testPath], doesn't: [used], the project's
  /// names the gap's code uses, the arguments the declarations of [unit]
  /// at [lines] give, how to call [entries], the code tested, and the
  /// packages it imports, faked by their channel. The last two count more.
  /// When [testContent] has tests, only the names [lines] hold count, as
  /// those tests show the rest and a longer request is slower.
  static String of(
    String projectPath, {
    required String testPath,
    required String testContent,
    required Set<String> used,
    required CompilationUnit unit,
    required List<int> lines,
    required String packageName,
    required Set<String> entries,
  }) {
    final testUnit = parseDart(testContent).unit;
    final shown = _Shown.of([testUnit]);
    final main = MirrorTest.mainBlockOf(testUnit);
    final names = main != null && CoverageTestDraft.testsIn(main).isNotEmpty
        ? {
            for (final token in identifierTokens(unit))
              if (used.contains(token.lexeme) &&
                  lines.contains(unit.lineInfo.lineAt(token.offset)))
                token.lexeme,
          }
        : {
            ...used,
            if (used.isNotEmpty)
              for (final line in lines) ..._argumentNamesAt(unit, line),
          };
    final packages = {
      for (final import in unit.directives.whereType<ImportDirective>())
        if (_packageOf(import.uri.stringValue ?? '') case final package?
            when package != packageName && !_commonPackages.contains(package))
          package,
    };
    final faked = {
      for (final package in packages)
        if (!shown.tellsOf(package)) package,
    };
    final wanted = names.union(entries).difference(shown.names);
    return _fewest(
      _examples(projectPath, testPath, wanted, faked),
      entries.union(faked),
    );
  }

  /// The package the `package:` [uri] names; null for any other URI.
  static String? _packageOf(String uri) => uri.startsWith(packageScheme)
      ? uri.substring(packageScheme.length).split('/').first
      : null;

  /// The names of the arguments given in the declaration of [unit] at
  /// [line]: a test giving `includePreviews` too shows how to check it.
  static Set<String> _argumentNamesAt(CompilationUnit unit, int line) {
    final names = _ArgumentNames();
    for (final declaration in unit.declarations) {
      if (unit.lineInfo.lineAt(declaration.offset) <= line &&
          line <= unit.lineInfo.lineAt(declaration.end)) {
        declaration.accept(names);
      }
    }
    return names.found;
  }

  /// The tests of the project at [projectPath], but those of [testPath],
  /// using some of [names] or faking some of [packages], each with what it
  /// shows of them.
  static List<_Example> _examples(
    String projectPath,
    String testPath,
    Set<String> names,
    Set<String> packages,
  ) {
    final wanted = {...names, ...packages};
    if (wanted.isEmpty) return const [];
    final found = <_Example>[];
    for (final path in ParsedSourceFile.handWritten(projectPath, const [
      ProjectPaths.testFolder,
    ])) {
      if (path == testPath) continue;
      final code = ProjectConfigReader.readIfExistsSync(path) ?? '';
      // Parsing every test file would take seconds
      if (!wanted.any(code.contains)) continue;
      final unit = parseDart(code).unit;
      final main = MirrorTest.mainBlockOf(unit);
      if (main == null) continue;
      final imports = [
        for (final import in unit.directives.whereType<ImportDirective>())
          import.toSource(),
      ].join('\n');
      for (final test in CoverageTestDraft.testsIn(main)) {
        if (test.length > AppMetric.aiCoverageExampleChars) continue;
        final nodes = _withHelpers(unit, test);
        final shown = _Shown.of(nodes);
        final shows = {
          ...names.where(shown.names.contains),
          ...packages.where(shown.tellsOf),
        };
        if (shows.isEmpty) continue;
        found.add((
          shows: shows,
          code: [
            imports,
            for (final node in nodes) code.substring(node.offset, node.end),
          ].join('\n\n'),
        ));
      }
    }
    return found;
  }

  /// [test] after the declarations of [unit] and of the blocks around it
  /// it uses, theirs included, as a test says little without its helpers;
  /// [test] alone when they are longer than an example may be.
  static List<AstNode> _withHelpers(CompilationUnit unit, Statement test) {
    final helpers = <String, AstNode>{
      for (final declaration in unit.declarations)
        for (final name in namesOf(declaration))
          if (name != CodeTaxonomy.mainFunction) name: declaration,
      for (
        AstNode? node = test.parent;
        node != null && node is! CompilationUnit;
        node = node.parent
      )
        if (node is Block)
          for (final statement in node.statements)
            for (final name in _localNamesOf(statement)) name: statement,
    };
    final kept = <AstNode>{test};
    final pending = <AstNode>[test];
    while (pending.isNotEmpty) {
      for (final token in identifierTokens(pending.removeLast())) {
        final helper = helpers[token.lexeme];
        if (helper != null && kept.add(helper)) pending.add(helper);
      }
    }
    final length = kept.fold(0, (sum, node) => sum + node.length);
    if (length > AppMetric.aiCoverageExampleChars) return [test];
    return kept.toList()..sort((a, b) => a.offset - b.offset);
  }

  /// The names [statement] declares.
  static List<String> _localNamesOf(Statement statement) => switch (statement) {
    FunctionDeclarationStatement(:final functionDeclaration) => [
      functionDeclaration.name.lexeme,
    ],
    VariableDeclarationStatement(:final variables) => [
      for (final variable in variables.variables) variable.name.lexeme,
    ],
    _ => const [],
  };

  /// The code of the fewest of [examples] showing the most, each next one
  /// showing something the others don't, one of [first] before all, the
  /// longest among equals, as it shows the most.
  static String _fewest(List<_Example> examples, Set<String> first) {
    final picked = <String>[];
    final shown = <String>{};
    int added(_Example example) {
      final fresh = example.shows.difference(shown);
      return fresh.length +
          fresh.intersection(first).length * AppMetric.aiCoverageFirstWeight;
    }

    while (picked.length < AppMetric.aiCoverageExamples) {
      final best = examples.fold<_Example?>(null, (best, example) {
        if (best == null) return example;
        final order = added(example).compareTo(added(best));
        return order > 0 || order == 0 && example.code.length > best.code.length
            ? example
            : best;
      });
      if (best == null || added(best) == 0) break;
      picked.add(best.code);
      shown.addAll(best.shows);
    }
    return picked.join('\n\n');
  }
}

/// A test, with its imports and helpers, and what it shows of what a gap
/// needs.
typedef _Example = ({Set<String> shows, String code});

/// What some code names: its identifiers and its texts.
class _Shown {
  _Shown._(this.names, this._texts);

  /// What [nodes] name.
  factory _Shown.of(Iterable<AstNode> nodes) {
    final names = <String>{};
    final texts = <String>[];
    for (final node in nodes) {
      final start = node is CompilationUnit
          ? node.declarations.firstOrNull?.beginToken
          : node.beginToken;
      for (
        var token = start;
        token != null && !token.isEof && token.offset < node.end;
        token = token.next
      ) {
        if (token.type == TokenType.IDENTIFIER) names.add(token.lexeme);
        if (token.type == TokenType.STRING) texts.add(token.lexeme);
      }
    }
    return _Shown._(names, texts);
  }

  /// The identifiers.
  final Set<String> names;

  final List<String> _texts;

  /// Whether a text names [package], as a plugin's channel does.
  bool tellsOf(String package) => _texts.any((text) => text.contains(package));
}

/// Collects the names of the arguments given by name.
class _ArgumentNames extends RecursiveAstVisitor<void> {
  /// The names found.
  final Set<String> found = {};

  @override
  void visitNamedArgument(NamedArgument node) {
    found.add(node.name.lexeme);
    super.visitNamedArgument(node);
  }
}
