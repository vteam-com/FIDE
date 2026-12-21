import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/magic_number_plan.dart';
import 'package:fide/models/magic_number_site.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/text_case.dart';
import 'package:fide/models/unique_name.dart';
import 'package:fide/services/resolved_code_runner.dart';
import 'package:fide/services/resolved_units.dart';

part 'magic_number_fixer.constant_namer.dart';
part 'magic_number_fixer.library_constants.dart';

/// Names the magic numbers fCheck finds, without AI: each number becomes a
/// `const` of its file, declared after its imports, typed as the number is
/// where it is written (`double` for the `16` of `SizedBox(width: 16)`),
/// named after where it is written (`_sizedBoxWidth`), and private, so no
/// other library sees it. fCheck doesn't report numbers declared `const`,
/// so the numbers named stop counting.
///
/// The same number written in the same place shares one constant across a
/// library; a name the library already uses anywhere is never taken, so a
/// constant shadows nothing and nothing shadows it.
class MagicNumberFixer {
  /// Creates a stateless fixer.
  const MagicNumberFixer();

  /// Reason for numbers in files the resolved code doesn't hold.
  static const String notAnalyzed = QualityStrings.notAnalyzed;

  /// Reason for numbers no longer at the line fCheck found them on.
  static const String moved = QualityStrings.changedSinceTheAnalysis;

  /// Reason for numbers whose type the resolved code doesn't tell.
  static const String untyped = QualityStrings.ofAnUnknownType;

  /// The fix naming the numbers at [sites] in the project at
  /// [projectPath], its code resolved off the UI thread by [runner].
  Future<MagicNumberPlan> plan(
    String projectPath,
    List<MagicNumberSite> sites,
    ResolvedCodeRunner runner,
  ) => runner.runResolved((units) => planResolved(projectPath, sites, units));

  /// [plan] over the code [units] resolve.
  static Future<MagicNumberPlan> planResolved(
    String projectPath,
    List<MagicNumberSite> sites,
    ResolvedUnits units,
  ) async {
    final paths = ProjectPaths(projectPath);
    final byFile = <String, List<MagicNumberSite>>{};
    for (final site in sites) {
      (byFile[site.path] ??= []).add(site);
    }
    final skipped = <String, int>{};
    void skip(String reason, [int count = 1]) {
      if (count > 0) skipped[reason] = (skipped[reason] ?? 0) + count;
    }

    final libraries = <String, _LibraryConstants>{};
    final edits = <SourceEdit>[];
    var replaced = 0;
    for (final path in byFile.keys.toList()..sort()) {
      final found = byFile[path]!;
      final unit = await units.unitOf(path);
      // A part's names are its library's, read from its defining file
      final library = unit == null
          ? null
          : await units.libraryOf(
              unit.libraryElement.firstFragment.source.fullName,
            );
      if (unit == null || library == null) {
        skip(notAnalyzed, found.length);
        continue;
      }
      final constants = libraries[library.units.first.path] ??=
          _LibraryConstants.of(library);
      final numbers = _NumberFinder.find(unit, found);
      skip(moved, found.length - numbers.length);
      final relative = paths.relativeOf(path);
      final declared = <String>[];
      for (final number in numbers) {
        final type = _typeOf(number);
        if (type == null) {
          skip(untyped);
          continue;
        }
        final code = unit.content.substring(number.offset, number.end);
        final constant = constants.constantFor(
          _ConstantNamer.wordsOf(number),
          _ConstantNamer.ownerWordsOf(number),
          type: type,
          code: code,
        );
        if (constant.isNew) declared.add(constant.declaration);
        edits.add(SourceEdit(relative, number.offset, code, constant.name));
        replaced++;
      }
      if (declared.isNotEmpty) {
        edits.add(_declarations(unit.unit, relative, declared));
      }
    }
    return MagicNumberPlan(
      fix: SourceFix.all(_label, [SourceFix(_label, edits)]),
      replaced: replaced,
      constants: libraries.values.fold(
        0,
        (sum, library) => sum + library.declared,
      ),
      skipped: skipped,
    );
  }

  /// What the fix does, as its outcome says.
  static const String _label = QualityStrings.makeNumberConstantsStep;

  /// The edit declaring [declared] in [unit], the file at [path]: after
  /// its last directive, else before its first declaration, so the
  /// comments a file starts with, such as its `// ignore:` ones, stay
  /// first.
  static SourceEdit _declarations(
    CompilationUnit unit,
    String path,
    List<String> declared,
  ) {
    final block = declared.join('\n');
    if (unit.directives.lastOrNull case final last?) {
      return SourceEdit(path, last.end, '', '\n\n$block');
    }
    return SourceEdit(path, unit.declarations.first.offset, '', '$block\n\n');
  }

  /// The type a constant standing for [number] takes, as written where it
  /// is: `double` for an integer passed as a `double`; null when unknown.
  static String? _typeOf(Expression number) {
    final type = number.staticType;
    if (type == null) return null;
    if (type.isDartCoreInt) return CodeTaxonomy.intType;
    if (type.isDartCoreDouble) return CodeTaxonomy.doubleType;
    return null;
  }
}

/// Finds again in a resolved file the numbers fCheck found at a line.
class _NumberFinder extends RecursiveAstVisitor<void> {
  _NumberFinder(this._unit, this._wanted);

  /// The numbers, as written, fCheck found at each line.
  final Map<int, Set<String>> _wanted;

  final ResolvedUnitResult _unit;

  /// The expressions to replace: each number, with its minus sign.
  final List<Expression> _found = [];

  /// The numbers of [sites] in [unit], each with its minus sign, so a
  /// constant pattern such as `case -5:` stays one.
  static List<Expression> find(
    ResolvedUnitResult unit,
    List<MagicNumberSite> sites,
  ) {
    final wanted = <int, Set<String>>{};
    for (final site in sites) {
      (wanted[site.line] ??= {}).add(site.value);
    }
    final finder = _NumberFinder(unit, wanted);
    unit.unit.accept(finder);
    return finder._found;
  }

  @override
  void visitDoubleLiteral(DoubleLiteral node) => _check(node, node.literal);

  @override
  void visitIntegerLiteral(IntegerLiteral node) => _check(node, node.literal);

  /// Adds [node], written [literal], when fCheck found it at its line.
  void _check(Literal node, Token literal) {
    final line = _unit.lineInfo.lineAt(node.offset);
    if (!(_wanted[line]?.contains(literal.lexeme) ?? false)) return;
    final parent = node.parent;
    _found.add(
      parent is PrefixExpression && parent.operator.type == TokenType.MINUS
          ? parent
          : node,
    );
  }
}
