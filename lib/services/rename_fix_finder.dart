import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/code_declaration.dart';
import 'package:fide/models/compile_error.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/error_fix.dart';
import 'package:fide/models/fix_stage.dart';
import 'package:fide/models/made_rename.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:fide/services/error_fix_finder.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/made_renames.dart';
import 'package:fide/services/name_locator.dart';
import 'package:fide/services/project_config_reader.dart';

/// Finishes a rename made by hand and left half done, the commonest cause
/// of a build broken in many files: the declarations renamed since the
/// last commit ([MadeRenames]) tell the new name of each use still on the
/// old one. Nothing outside Git, nor of a rename committed.
class RenameFixFinder implements ErrorFixFinder {
  /// Creates the finder of the project at [_projectPath], reading its last
  /// commit with [_git].
  RenameFixFinder(this._git, this._projectPath);

  /// The names an error's message quotes, the first the one not found, then
  /// such as the type it isn't declared in, without its type arguments; not
  /// the apostrophe of `isn't`.
  static final RegExp _quoted = RegExp(r"(?<!\w)'([\w$]+)[^']*'");

  final GitDiffs _git;

  final String _projectPath;

  /// The last commit's text of each file read so far, by path.
  final Map<String, String> _committed = {};

  @override
  Future<List<ErrorFix>> fixesOf(
    List<CompileError> errors, {
    AiCancelToken? cancel,
  }) async {
    final renames = await _madeRenames();
    if (renames.isEmpty) return const [];
    final files = <String, ParseStringResult>{};
    final fixes = <ErrorFix>[];
    for (final error in errors) {
      final from = _quotedIn(error).firstOrNull;
      final candidates = [
        for (final rename in renames)
          if (rename.from == from) rename,
      ];
      if (from == null || candidates.isEmpty) continue;
      final file = files[error.path] ??= parseDart(
        await const ProjectConfigReader().readIfExists(error.path) ?? '',
      );
      final written = _nameIn(file.unit, from, error);
      if (written == null) continue;
      final reaching = candidates.where(
        (rename) => _reaches(rename, error, file, written),
      );
      // Declared by none the error tells of, it may be inherited: the
      // errors left once renamed tell
      final names = {
        for (final rename in reaching.isEmpty ? candidates : reaching)
          rename.to,
      };
      if (names.length != 1) continue;
      fixes.add(
        ErrorFix(
          error,
          stage: FixStage.names,
          title: QualityStrings.changedName(from, names.single),
          renamed: {from, names.single},
          edits: {
            error.path: [TextEdit(written.offset, from.length, names.single)],
          },
        ),
      );
    }
    return fixes;
  }

  /// The names [error]'s message quotes.
  static Iterable<String> _quotedIn(CompileError error) =>
      _quoted.allMatches(error.message).map((quoted) => quoted.group(1)!);

  /// The first [name] in the code of [unit] that [error] is on, `name` in
  /// `this.name` or `name = text`; null when it holds none.
  static Token? _nameIn(
    CompilationUnit unit,
    String name,
    CompileError error,
  ) => identifierTokens(unit)
      .where(
        (token) =>
            token.lexeme == name &&
            token.offset >= error.offset &&
            token.end <= error.offset + error.subject.length,
      )
      .firstOrNull;

  /// The renames made since the last commit in the files changed since.
  Future<Set<MadeRename>> _madeRenames() async {
    final versions = <(String, String)>[];
    for (final path in (await _git.changedDartFiles(
      _projectPath,
    )).take(AppMetric.renamedFilesRead)) {
      final before = _committed[path] ??= await _git.headContent(path);
      if (before.isEmpty) continue;
      final file = File(path);
      if (!await file.exists()) continue;
      versions.add((before, await file.readAsString()));
    }
    if (versions.isEmpty) return const {};
    return Isolate.run(
      () => {
        for (final (before, after) in versions)
          ...MadeRenames.between(before, after),
      },
    );
  }

  /// Whether [error], on the old name of [rename], [written] in [file], is
  /// on what was renamed, not on another declaration of that name: a
  /// parameter in a call of its function, a member of the type the error
  /// names or lies in, or a name standing on its own.
  static bool _reaches(
    MadeRename rename,
    CompileError error,
    ParseStringResult file,
    Token written,
  ) {
    final container = rename.container;
    if (rename.isParameter) return container == _calleeOf(error, file.unit);
    // Nothing but a member follows a dot, `?.` and `..` included
    if (container == null) {
      return !(written.previous?.lexeme.endsWith('.') ?? false);
    }
    if (_quotedIn(error).contains(container)) return true;
    return CodeDeclarations.of(file.content).any(
      (CodeDeclaration declaration) =>
          declaration.container == null &&
          declaration.name == container &&
          declaration.contains(error.location.line),
    );
  }

  /// What the call [error] names an argument of calls, as a parameter's
  /// [MadeRename.container] names it: `Product`, `Product.named`; null when
  /// [error] is on no argument's name.
  static String? _calleeOf(CompileError error, CompilationUnit unit) {
    final argument = NameLocator.nodeAt(
      unit,
      error.offset,
    ).thisOrAncestorOfType<NamedArgument>();
    return switch (argument?.parent?.parent) {
      MethodInvocation(:final target, :final methodName) =>
        target == null ? methodName.name : '$target.${methodName.name}',
      InstanceCreationExpression(:final constructorName) =>
        constructorName.toSource(),
      _ => null,
    };
  }
}
