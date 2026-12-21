import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/source_declaration.dart';
import 'package:fide/services/declaration_finder.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:path/path.dart' as p;

/// Renames the declaration at [line] and [column] (from 1) of the Dart file
/// at [path], relative to the project root, and every use of it, to
/// [newName], through the project's resolved analysis, checked to compile;
/// completes with the absolute paths of the files written.
typedef SymbolRename = Future<Iterable<String>> Function(
  String path, {
  required int line,
  required int column,
  required String newName,
});

/// Renames a declaration the AI agent names, and every use of it, in one
/// call: what a model otherwise does with a `replace_in_file` per place,
/// reading each file first, six steps for a method used in one file, and
/// missing the uses in other files and the tests.
class DeclarationRename {
  /// Creates the rename finding declarations in [_files] and renaming them
  /// with [_rename].
  const DeclarationRename(this._files, this._rename);

  /// The project's files.
  final ProjectFileStore _files;

  /// Renames a declaration and its uses.
  final SymbolRename _rename;

  /// Renames the one declaration of [written], a name or `Type.member`,
  /// in the file at [path] when given, to [newName] (a `Type.member` written there keeps its last name),
  /// and answers with where it is and the files written, at most
  /// [AppMetric.aiReferencesListed] of them.
  ///
  /// Throws an [UnresolvedNameException] when the project declares no
  /// such name or several, and as [SymbolRename] does.
  Future<String> rename(String written, String newName, {String? path}) async {
    final found = await DeclarationFinder(_files).single(written, path: path);
    final SourceDeclaration(path: declaredIn, :declaration) = found;
    final name = newName.split('.').last.trim();
    final changed = [
      for (final file in await _rename(
        declaredIn,
        line: declaration.start.line,
        column: declaration.start.column,
        newName: name,
      ))
        p.relative(file, from: _files.root),
    ]..sort();
    final listed = changed.take(AppMetric.aiReferencesListed);
    return [
      'Renamed ${declaration.qualifiedName} ($declaredIn:${declaration.line}) '
          'to '
          '$name in ${changed.length.count(AppStrings.fileNoun)}, checked to '
          'compile:',
      ...listed,
      if (changed.length > listed.length)
        '… and ${changed.length - listed.length} more.',
    ].join('\n');
  }
}
