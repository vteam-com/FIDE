import 'package:analyzer/dart/analysis/analysis_context.dart';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fide/models/file_extension.dart';
import 'package:path/path.dart' as p;

/// A project's code resolved by the analyzer, each file resolved once and
/// kept until it, or a library it depends on, changes: a project-wide
/// analysis run again after a save so resolves only the files the save
/// reaches, not the whole project.
///
/// A kept result is current while its library's element is the one the
/// analysis holds now: the analyzer builds a library's element again
/// when one of its files, or a library it depends on, changes, and keeps
/// it otherwise. Whoever owns [collection] tells it the files changed
/// (`AnalysisContext.changeFile`, then `applyPendingFileChanges`) before
/// asking, and calls [forget] with the files deleted.
class ResolvedUnits {
  /// Resolves the files of [collection].
  ResolvedUnits(this.collection);

  /// The analysis contexts resolving the files.
  final AnalysisContextCollection collection;

  /// The resolved libraries kept, by the path of their defining file.
  final Map<String, ResolvedLibraryResult> _libraries = {};

  /// The resolved files kept, by path.
  final Map<String, ResolvedUnitResult> _units = {};

  /// The analyzed Dart files within [folders] (absolute paths): each
  /// folder's in turn, in the order given, sorted by path, as a collection
  /// of those folders alone lists them.
  List<String> dartFilesUnder(List<String> folders) {
    final byFolder = {for (final folder in folders) folder: <String>[]};
    for (final context in collection.contexts) {
      for (final path in context.contextRoot.analyzedFiles()) {
        if (fileExtensionOf(path) != FileExtension.dart) continue;
        for (final folder in folders) {
          if (p.isWithin(folder, path)) byFolder[folder]!.add(path);
        }
      }
    }
    return [for (final paths in byFolder.values) ...paths..sort()];
  }

  /// The file at [path] resolved, kept while current; null when it can't
  /// be, such as outside the analyzed folders.
  Future<ResolvedUnitResult?> unitOf(String path) async {
    final context = _contextFor(path);
    if (context == null) return null;
    final kept = _units[path];
    if (kept != null && await _isCurrent(context, path, kept.libraryElement)) {
      return kept;
    }
    final result = await context.currentSession.getResolvedUnit(path);
    if (result is! ResolvedUnitResult) return null;
    return _units[path] = result;
  }

  /// The library whose defining file is at [path] resolved, kept while
  /// current; null when it can't be, such as for a part file.
  Future<ResolvedLibraryResult?> libraryOf(String path) async {
    final context = _contextFor(path);
    if (context == null) return null;
    final kept = _libraries[path];
    if (kept != null && await _isCurrent(context, path, kept.element)) {
      return kept;
    }
    final result = await context.currentSession.getResolvedLibrary(path);
    if (result is! ResolvedLibraryResult) return null;
    return _libraries[path] = result;
  }

  /// Drops what is kept of the files at [paths], such as once deleted.
  void forget(Iterable<String> paths) {
    for (final path in paths) {
      _units.remove(path);
      _libraries.remove(path);
    }
  }

  /// The context analyzing [path]; null when none does.
  AnalysisContext? _contextFor(String path) {
    try {
      return collection.contextFor(path);
    } on StateError {
      return null;
    }
  }

  /// Whether [library], kept for the file at [path], is still the
  /// element [context] holds for that file's library, so what was
  /// resolved against it still is.
  static Future<bool> _isCurrent(
    AnalysisContext context,
    String path,
    LibraryElement library,
  ) async {
    final unit = await context.currentSession.getUnitElement(path);
    return unit is UnitElementResult &&
        identical(unit.fragment.element, library);
  }
}
