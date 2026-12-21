import 'dart:isolate';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/code_declaration.dart';
import 'package:fide/models/code_declaration_kind.dart';
import 'package:fide/models/source_declaration.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:path/path.dart' as p;

part 'declaration_finder.unresolved_name_exception.dart';

/// Finds where the project's hand-written Dart code declares a name, by
/// its AST: the one way the AI agent and the links of its replies find a
/// declaration.
class DeclarationFinder {
  /// Creates a finder reading the project through [_files].
  const DeclarationFinder(this._files);

  /// The project's files.
  final ProjectFileStore _files;

  /// The declarations of [name], a name or `Type.member`, in the order of
  /// their files, then of their lines; only the files holding it as a
  /// whole word are parsed, however many files there are, on a background
  /// isolate.
  Future<List<SourceDeclaration>> find(String name) =>
      _find(name, inOneFile: false);

  /// The one declaration of [written], a name or `Type.member`, as [find]
  /// reads it, in the file at [path] (relative to the project root) when
  /// given, its constructors left out: a type named finds the type, whose
  /// uses and renames hold its constructors'.
  ///
  /// Throws an [UnresolvedNameException] when the project declares no
  /// such name, only constructors of it, or several, listing them so the
  /// model asks again for one.
  Future<SourceDeclaration> single(String written, {String? path}) async {
    final name = written.trim();
    final declared = [
      for (final entry in await find(name))
        if (path == null || p.equals(entry.path, path)) entry,
    ];
    final found = [
      for (final entry in declared)
        if (entry.declaration.kind != CodeDeclarationKind.constructor) entry,
    ];
    return switch (found) {
      [final one] => one,
      [] when declared.isNotEmpty => throw UnresolvedNameException(
        '$name is a constructor: name its type instead.',
      ),
      [] => throw UnresolvedNameException(
        'No declaration of $name in ${path ?? 'the project\'s Dart code'}: it may '
        'come from a package or the SDK, or be spelled otherwise.',
      ),
      _ => throw UnresolvedNameException(_ambiguous(name, found)),
    };
  }

  /// What [single] says when [found], the declarations of [name], are
  /// several.
  static String _ambiguous(String name, List<SourceDeclaration> found) => [
    '$name is declared ${found.length} times; call again with one of:',
    for (final SourceDeclaration(:path, :declaration) in found.take(
      AppMetric.aiDeclarationsListed,
    ))
      '${declaration.qualifiedName} ($path:${declaration.line})',
    if (found.length > AppMetric.aiDeclarationsListed)
      '… and ${found.length - AppMetric.aiDeclarationsListed} more.',
  ].join('\n');

  /// The declarations of [name], as [find] reads them, when one file alone
  /// declares it; none when no file or several do, such as `build`, the
  /// files after the second declaring it left unparsed.
  Future<List<SourceDeclaration>> findInOneFile(String name) =>
      _find(name, inOneFile: true);

  /// The declarations of [name] in the files naming it, those of a single
  /// file only when [inOneFile].
  Future<List<SourceDeclaration>> _find(
    String name, {
    required bool inOneFile,
  }) async {
    final paths = await _files.dartFilesNaming(name.split('.').first);
    if (paths.isEmpty) return const [];
    final contents = [for (final path in paths) await _files.read(path)];
    final found = await Isolate.run(
      () => _declaredIn(contents, name, inOneFile: inOneFile),
    );
    return [
      for (final (index, declaration) in found)
        SourceDeclaration(paths[index], declaration),
    ];
  }

  /// The declarations of [name] in [contents], each with the index of its
  /// file; when [inOneFile], none once a second file declares it.
  static List<(int, CodeDeclaration)> _declaredIn(
    List<String> contents,
    String name, {
    required bool inOneFile,
  }) {
    final found = <(int, CodeDeclaration)>[];
    for (final (index, content) in contents.indexed) {
      final declared = [
        for (final declaration in CodeDeclarations.of(content))
          if (declaration.isNamed(name)) (index, declaration),
      ];
      if (declared.isEmpty) continue;
      if (inOneFile && found.isNotEmpty) return const [];
      found.addAll(declared);
    }
    return found;
  }
}
