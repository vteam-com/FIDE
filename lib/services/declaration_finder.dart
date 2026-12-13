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
  /// whole word are parsed, however many files there are.
  Future<List<SourceDeclaration>> find(String name) async => [
    for (final path in await _files.dartFilesNaming(name.split('.').first))
      for (final declaration in CodeDeclarations.of(await _files.read(path)))
        if (declaration.isNamed(name)) SourceDeclaration(path, declaration),
  ];
}
