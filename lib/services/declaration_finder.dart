import 'dart:isolate';

import 'package:fide/models/code_declaration.dart';
import 'package:fide/models/source_declaration.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:fide/services/project_file_store.dart';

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
