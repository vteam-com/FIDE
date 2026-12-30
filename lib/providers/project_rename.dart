import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/spelling_providers.dart';
import 'package:path/path.dart' as p;

/// Renames the file or folder at [from] to [to], absolute paths in the
/// open project, reading providers with [read] (a `ref.read`): the one
/// way the project tree and the AI agent rename, as File Layout's Move
/// moves files. Every `import`, `export` and `part` across the project
/// naming a Dart file it renames (the file, or each one in the folder)
/// points at its new path, and a tab showing a renamed file shows it
/// there. Completes with the files it wrote, text by absolute path: each
/// renamed Dart file at its new path, and each other file whose
/// directives changed.
///
/// Throws a [StateError], changing nothing, when no project is open,
/// nothing is at [from] or something is at [to]. A missing folder of [to]
/// is created.
Future<Map<String, String>> renameInProject(
  ProviderRead read,
  String from,
  String to, {
  required bool isDirectory,
}) async {
  final projectPath = read(currentProjectPathProvider);
  if (projectPath == null) throw StateError(AppStrings.noProjectIsOpen);
  final paths = ProjectPaths(projectPath);
  final entries = read(fileEntryServiceProvider);
  if (!entries.exists(from)) {
    throw StateError(
      EditorStrings.fromIsGoneCheckAgain(paths.relativeOf(from)),
    );
  }
  // A file moved onto another would replace it
  if (entries.exists(to)) {
    throw StateError(AppStrings.alreadyExists(paths.relativeOf(to)));
  }
  final mover = read(fileMoverProvider);
  final dartFiles = isDirectory
      ? [
          for (final path in await mover.listDartFiles(projectPath))
            if (p.isWithin(from, path)) path,
        ]
      : [if (isDartPath(from)) from];
  final moves = {
    for (final path in dartFiles)
      paths.relativeOf(path): paths.relativeOf(
        ProjectPaths.renamed(path, from: from, to: to) ?? path,
      ),
  };
  final packageName = await read(projectConfigReaderProvider)
      .packageName(projectPath);
  return read(projectEditorProvider).applyRename(
    from,
    to,
    rename: () => entries.rename(from, to, isDirectory: isDirectory),
    edit: () async => moves.isEmpty
        ? const {}
        : await mover.plan(projectPath, moves, packageName: packageName),
  );
}

/// Renames the declaration starting at [line] and [column] (from 1) of
/// [filePath], absolute, in the open project, and every use of it, to
/// [newName], reading providers with [read] (a `ref.read`): the one way
/// the outline and the AI agent rename code, through the project's
/// resolved analysis, checked to add no compile error. Open files are
/// saved first, and the files rewritten reload in the editor; completes
/// with them, text by absolute path.
///
/// Throws a [StateError] when no project is open, and as
/// `SymbolRenamer.rename` does, writing nothing.
Future<Map<String, String>> renameDeclarationInProject(
  ProviderRead read,
  String filePath, {
  required int line,
  required int column,
  required String newName,
}) {
  final finder = read(referenceFinderProvider);
  if (finder == null) throw StateError(AppStrings.noProjectIsOpen);
  return read(projectEditorProvider).applyEdits(
    () => finder.rename(
      filePath: filePath,
      line: line,
      column: column,
      newName: newName,
    ),
  );
}

/// Replaces the misspelled [word] with [correction] across the open
/// project's Dart code and English text, names, comments and strings alike,
/// reading providers with [read] (a `ref.read`): the Spelling card's Rename
/// for the AI agent. Open files are saved first, and the files rewritten
/// reload in the editor; completes with them, text by absolute path.
///
/// Throws a [StateError] when no project is open.
Future<Map<String, String>> correctSpellingInProject(
  ProviderRead read,
  String word,
  String correction,
) async {
  final projectPath = read(currentProjectPathProvider);
  if (projectPath == null) throw StateError(AppStrings.noProjectIsOpen);
  return read(projectEditorProvider).applyEdits(
    () => read(spellingFixerProvider).plan(projectPath, word, correction),
  );
}
