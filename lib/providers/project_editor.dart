import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/file_changed_exception.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Writes the files a project-wide edit returns, keyed by absolute path,
/// as [ProjectEditor.applyEdits] does.
typedef ApplyEdits = Future<Map<String, String>> Function(
  Future<Map<String, String>> Function() edit,
);

/// Writes the files a project-wide edit moving files returns, keyed by
/// absolute path, then deletes the moved ones, as
/// [ProjectEditor.applyMoves] does.
typedef ApplyMoves = Future<Map<String, String>> Function(
  Map<String, String> moves,
  Future<Map<String, String>> Function() edit,
);

/// The [ProjectEditor] writing project-wide edits around the editor's
/// open documents.
final projectEditorProvider = Provider<ProjectEditor>(
  (ref) => ProjectEditor(
    documents: ref.read(openDocumentsProvider.notifier),
    reader: ref.read(fileContentReaderProvider),
  ),
);

/// Applies project-wide edits (a rename, a replace-all, a class split, a
/// move...), the one way such edits reach the disk, keeping the editor's
/// open documents right: their unsaved edits saved first, none edited
/// meanwhile overwritten, and their tabs following the files moved.
class ProjectEditor {
  /// Creates an editor of the project's files writing them with [reader]
  /// around the open [documents].
  const ProjectEditor({required this._documents, required this._reader});

  final OpenDocumentsNotifier _documents;

  final FileContentReader _reader;

  /// Applies a project-wide edit.
  ///
  /// Every document with unsaved edits is saved first, so [edit] computes
  /// its changes from what the user sees and no editor later writes its
  /// buffer over them. The files [edit] returns, keyed by absolute path,
  /// are then written and reloaded in the editor; they are returned too.
  ///
  /// Throws, writing nothing, when one of them was edited again while
  /// [edit] ran.
  Future<Map<String, String>> applyEdits(
    Future<Map<String, String>> Function() edit,
  ) async => _write(await _plan(edit));

  /// Applies a project-wide edit moving files, [moves] giving each one's
  /// new absolute path by its current one: [edit]'s files are written as
  /// [applyEdits] writes them, the moved ones among them at their new
  /// path, then the moved files are deleted where they were, and a tab
  /// showing one shows it at its new path, in the same place. [moves] is
  /// read once [edit] has run, so [edit] may fill it as it plans.
  Future<Map<String, String>> applyMoves(
    Map<String, String> moves,
    Future<Map<String, String>> Function() edit,
  ) async {
    final files = await applyEdits(edit);
    for (final path in moves.keys) {
      await _reader.delete(path);
    }
    _documents.follow((path) => moves[path], files);
    return files;
  }

  /// Renames the file or folder at [from], absolute, to [to] with
  /// [rename], as a project-wide edit: [edit]'s files, keyed by their
  /// absolute path after the rename (those naming a renamed Dart file,
  /// rewritten), are planned as [applyEdits] plans them, before anything
  /// moves, then [rename] runs, they are written, and a tab showing a file
  /// renamed shows it at its new path, in the same place.
  Future<Map<String, String>> applyRename(
    String from,
    String to, {
    required Future<void> Function() rename,
    required Future<Map<String, String>> Function() edit,
  }) async {
    final files = await _plan(edit);
    await rename();
    await _write(files);
    _documents.follow(
      (path) => ProjectPaths.renamed(path, from: from, to: to),
      files,
    );
    return files;
  }

  /// Rewrites the file at [path] with what [edit] makes of its saved text,
  /// formatted by [formatter], through [applyEdits]; returns the text
  /// [edit] made and the formatted text written, or null, writing
  /// nothing, when [edit] returns null.
  Future<({String edited, String written})?> applyFileEdit(
    String path,
    String? Function(String content) edit, {
    required CodeFormatter formatter,
  }) async {
    ({String edited, String written})? result;
    await applyEdits(() async {
      final edited = edit(await _reader.readToEdit(path));
      if (edited == null) return const {};
      final written = await formatter.formatOrKeep(path, edited);
      result = (edited: edited, written: written);
      return {path: written};
    });
    return result;
  }

  /// The files [edit] returns, once every document is saved; throws when
  /// one of them was edited again while [edit] ran: see [applyEdits].
  Future<Map<String, String>> _plan(
    Future<Map<String, String>> Function() edit,
  ) async {
    await _documents.saveAll();
    final files = await edit();
    if (_documents.unsavedAmong(files.keys) case final editedMeanwhile?) {
      throw FileChangedException(
        EditorStrings.editedMeanwhile(p.basename(editedMeanwhile)),
      );
    }
    return files;
  }

  /// Writes [files], text by absolute path, and reloads the documents
  /// showing them; returns them.
  Future<Map<String, String>> _write(Map<String, String> files) async {
    for (final MapEntry(key: path, value: content) in files.entries) {
      await _reader.write(path, content);
    }
    if (files.isNotEmpty) await _documents.reloadWritten(files.keys);
    return files;
  }
}
