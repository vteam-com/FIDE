import 'dart:async';
import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/open_documents.dart';
import 'package:fide/services/project_diagnostics_source.dart';
import 'package:logging/logging.dart';

/// Reads what `dart analyze` would find in a project from an analysis
/// kept running, such as the Dart language server's, instead of running
/// it again: the same diagnostics, printed as it prints them, as long as
/// the analysis sees every file as saved.
///
/// It refuses (null), for `dart analyze` to run instead, when the
/// analysis may see a file otherwise: a file it is shown has edits not
/// saved or differs from the file on disk, an edit comes while it reads,
/// or a file it can't read again at once was written.
class ServerDartAnalysis {
  /// Creates the reader checking the editor's documents, as
  /// [_documents] returns them, against the files the analysis is shown.
  ServerDartAnalysis(this._documents);

  /// The editor's open documents as they are now.
  final OpenDocuments Function() _documents;

  final Logger _logger = Logger('ServerDartAnalysis');

  /// What `dart analyze` would find in the project at [projectPath], from
  /// [source]'s diagnostics once settled; null when [source] can't stand
  /// in for it, or [stop] completes first.
  Future<DartAnalysis?> read(
    String projectPath,
    ProjectDiagnosticsSource source, {
    Future<void>? stop,
  }) async {
    if (!source.hasAnalyzed) return null;
    final documents = _documents();
    final lateWrites = source.lateWrites;
    if (!await _showsSaved(documents, source)) return null;
    // CodeForge sends the server the editor's last edits once edits pause
    await Future.any([
      Future<void>.delayed(AppDuration.languageServerSyncPause),
      ?stop,
    ]);
    if (!identical(_documents(), documents)) return null;
    final printed = await source.settledDiagnostics(stop: stop);
    // An edit or a write meanwhile may show in some files' diagnostics
    if (printed == null ||
        !identical(_documents(), documents) ||
        source.lateWrites != lateWrites) {
      return null;
    }
    return DartAnalysis.printed(printed, rootPath: projectPath);
  }

  /// Whether every file [source] is shown is among [documents], its text
  /// read, saved and the same as on disk, so [source] analyzes it as
  /// saved.
  Future<bool> _showsSaved(
    OpenDocuments documents,
    ProjectDiagnosticsSource source,
  ) async {
    for (final path in source.shownFiles) {
      final index = documents.indexOf(path);
      if (index == OpenDocuments.noActiveDocument) return false;
      final document = documents.documents[index];
      if (document.isDirty || document.isUnreadable) return false;
      try {
        if (await File(path).readAsString() != document.content) return false;
      } on FileSystemException catch (error) {
        _logger.fine("Couldn't compare $path with its document: $error");
        return false;
      }
    }
    return true;
  }
}
