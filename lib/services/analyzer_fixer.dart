import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/import_migrations.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_files.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/deprecated_import_hider.dart';
import 'package:fide/services/file_snapshot.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/pubspec_upgrader.dart';
import 'package:fide/services/resolved_code_runner.dart';
import 'package:path/path.dart' as p;

/// What [AnalyzerFixer.fix] did: the files it changed, by absolute path,
/// and `dart analyze`'s findings before and after.
typedef AnalyzerFixResult = ({
  List<String> changedFiles,
  DartAnalysis before,
  DartAnalysis after,
});

/// Fixes what `dart analyze` reports with code alone, and finishes the
/// job the way a careful hand fix would. `dart fix` applies its fixes,
/// then FIDE completes what its bulk fixes leave half done: it pins the
/// packages they add with `any`, moves the imports of the files they
/// skipped to the library they moved the others to ([ImportMigrations]),
/// and hides the deprecated names a new import makes ambiguous
/// ([DeprecatedImportHider]). `dart fix` then tidies the imports, and
/// `dart analyze` checks the result: a fix leaving more errors than it
/// found puts every file back as it was.
class AnalyzerFixer {
  /// Creates the fixer applying `dart fix` with [_fixer], checking with
  /// [_analyzer], pinning packages with [_maintenance], resolving with
  /// what [_resolved] returns, listing files with [_walker] and
  /// formatting with [_formatter].
  const AnalyzerFixer({
    required this._fixer,
    required this._analyzer,
    required this._maintenance,
    required this._resolved,
    required this._walker,
    required this._formatter,
  });

  final DartAnalyzer _analyzer;

  final DartFixer _fixer;

  final CodeFormatter _formatter;

  final ProjectMaintenanceService _maintenance;

  /// The open project's kept resolution, read when the fix runs; null
  /// without one, the ambiguous imports then left to the final check.
  final ResolvedCodeRunner? Function() _resolved;

  final ProjectFileWalker _walker;

  /// The files a pubspec is written in, which `dart fix` edits when it
  /// adds a package.
  static const Set<String> _pubspecNames = {
    Pubspec.fileName,
    Pubspec.lockFileName,
  };

  /// Applies to the project at [projectPath] the `dart fix` fixes of the
  /// codes [select] picks from those a dry run proposes, then completes
  /// them, as the class says. The last `dart fix` pass also applies
  /// [tidy], the codes of the imports the repairs leave unused or
  /// duplicated, when the project reports them. Throws, every file put
  /// back as it was, when the result has more errors than the project
  /// had, when a step fails, or when [cancel] is cancelled between steps.
  Future<AnalyzerFixResult> fix(
    String projectPath, {
    required Set<String> Function(Set<String> fixable) select,
    Set<String> tidy = const {},
    AiCancelToken? cancel,
    void Function(String step)? onProgress,
  }) async {
    onProgress?.call(QualityStrings.runningDartAnalyze);
    final before = await _analyzer.analyze(projectPath);
    final codes = select(await _fixableCodes(projectPath));
    if (codes.isEmpty) {
      return (changedFiles: const <String>[], before: before, after: before);
    }
    cancel?.throwIfCancelled();
    final walker = _walker;
    final snapshot = await Isolate.run(
      () => FileSnapshot.take(_fixableFilesIn(walker, projectPath)),
    );
    var kept = false;
    try {
      onProgress?.call(QualityStrings.applyingDartFixes);
      await _fixer.apply(projectPath, codes);
      cancel?.throwIfCancelled();
      await _pinAddedPackages(projectPath, snapshot, onProgress);
      cancel?.throwIfCancelled();
      onProgress?.call(QualityStrings.completingDartFixes);
      await _finishMigrations(snapshot, before);
      await _hideDeprecated(snapshot);
      cancel?.throwIfCancelled();
      final again = await _fixableCodes(projectPath);
      final last = {...select(again), ...again.intersection(tidy)};
      if (last.isNotEmpty) await _fixer.apply(projectPath, last);
      cancel?.throwIfCancelled();
      onProgress?.call(QualityStrings.runningDartAnalyze);
      final after = await _analyzer.analyze(projectPath);
      if (after.errorCount > before.errorCount) {
        throw StateError(_worseMessage(before, after));
      }
      kept = true;
      return (
        changedFiles: await Isolate.run(snapshot.changedPaths),
        before: before,
        after: after,
      );
    } finally {
      if (!kept) await _restore(projectPath, snapshot);
    }
  }

  /// The codes `dart fix` can fix in the project at [projectPath] now;
  /// throws when its dry run fails.
  Future<Set<String>> _fixableCodes(String projectPath) async =>
      await _fixer.fixableCodes(projectPath) ??
      (throw Exception(QualityStrings.dartFixDryRunFailed));

  /// Pins each package `dart fix` added to the project at [projectPath]
  /// with `any` to the version it resolves, or gets the dependencies when
  /// it changed pubspec.yaml otherwise; [snapshot] holds pubspec.yaml
  /// before the fix. The entries `dart fix` wrote go first, so `pub add`
  /// writes each where its section's entries are, not after the blank
  /// line `dart fix` appended them past.
  Future<void> _pinAddedPackages(
    String projectPath,
    FileSnapshot snapshot,
    void Function(String step)? onProgress,
  ) async {
    final file = File(ProjectPaths(projectPath).pubspec);
    final before = snapshot.contentOf(file.path);
    final after = await file.readAsString();
    if (before == null || before == after) return;
    final added = PubspecUpgrader.addedUnpinned(before, after);
    if (added.isEmpty) return _maintenance.getDependencies(projectPath);
    onProgress?.call(QualityStrings.pinningPackages(added.join(', ')));
    final names = [
      for (final name in added)
        name.startsWith(PubspecUpgrader.devPrefix)
            ? name.substring(PubspecUpgrader.devPrefix.length)
            : name,
    ];
    await file.writeAsString(PubspecUpgrader.remove(after, names).yaml);
    await _maintenance.addDependencies(projectPath, added);
  }

  /// Moves the imports of the files `dart fix` left on a deprecated
  /// library, as [before] reports them, that it moved the others away
  /// from, as [ImportMigrations] learns from the files of [snapshot] it
  /// changed, then formats the files written.
  Future<void> _finishMigrations(
    FileSnapshot snapshot,
    DartAnalysis before,
  ) async {
    final deprecatedLines = <String, Set<int>>{};
    for (final diagnostic in before.diagnostics) {
      if (diagnostic.code == ImportMigrations.deprecatedCode) {
        (deprecatedLines[p.normalize(diagnostic.path)] ??= {}).add(
          diagnostic.line,
        );
      }
    }
    final written = await Isolate.run(
      () => _migrated(snapshot, deprecatedLines),
    );
    await _formatter.formatFiles(written);
  }

  /// The paths of the Dart files of [snapshot] moved to the libraries the
  /// files changed since moved to away from a deprecated one, on the lines
  /// [deprecatedLines] lists by path, written.
  static Future<List<String>> _migrated(
    FileSnapshot snapshot,
    Map<String, Set<int>> deprecatedLines,
  ) async {
    final dart = snapshot.paths.where(_isDart).toList();
    final current = {
      for (final path in dart)
        if (File(path).existsSync()) path: File(path).readAsStringSync(),
    };
    final migrations = ImportMigrations.learnedFrom(
      {
        for (final path in dart)
          if (snapshot.contentOf(path) case final old?
              when current[path] != null && current[path] != old)
            path: old,
      },
      current,
      deprecatedLines: deprecatedLines,
    );
    final written = <String>[];
    for (final MapEntry(key: path, value: content) in current.entries) {
      final moved = migrations.applyTo(content);
      if (moved == content) continue;
      await File(path).writeAsString(moved);
      written.add(path);
    }
    return written;
  }

  /// Hides each deprecated name two imports define in the Dart files of
  /// [snapshot] changed since, on the open project's kept resolution,
  /// then formats the files written; nothing without one.
  Future<void> _hideDeprecated(FileSnapshot snapshot) async {
    final resolved = _resolved();
    if (resolved == null) return;
    final paths = (await Isolate.run(snapshot.changedPaths))
        .where(_isDart)
        .toList();
    final fixes = await resolved.runResolved(
      (units) => DeprecatedImportHider.fixesIn(units, paths),
    );
    for (final MapEntry(key: path, value: content) in fixes.entries) {
      await File(path).writeAsString(content);
    }
    await _formatter.formatFiles(fixes.keys.toList());
  }

  /// Puts every file of [snapshot] changed since back as it was, getting
  /// the dependencies of the project at [projectPath] again when its
  /// pubspec.yaml changed.
  Future<void> _restore(String projectPath, FileSnapshot snapshot) async {
    final changed = await Isolate.run(snapshot.changedPaths);
    if (changed.isEmpty) return;
    await Isolate.run(snapshot.restore);
    if (changed.contains(ProjectPaths(projectPath).pubspec)) {
      await _maintenance.getDependencies(projectPath);
    }
  }

  /// Why a fix whose result, [after], has more errors than [before] is
  /// not kept, naming the first new one.
  static String _worseMessage(DartAnalysis before, DartAnalysis after) {
    final added = after.errorCount - before.errorCount;
    final known = {
      for (final diagnostic in before.diagnostics) diagnostic.message,
    };
    final first = after.diagnostics.firstWhere(
      (diagnostic) => !known.contains(diagnostic.message),
      orElse: () => after.diagnostics.first,
    );
    return QualityStrings.dartFixWouldAddErrors(
      added.count(AppStrings.errorNoun),
      '${first.message} (${first.code})',
    );
  }

  /// The files under [root] a fix may change, listed by [walker]: the Dart
  /// files and the pubspecs.
  static List<String> _fixableFilesIn(ProjectFileWalker walker, String root) =>
      [
        for (final entity in walker.entitiesSync(root))
          if (entity is File &&
              (ProjectFiles.isListed(entity.path, FileExtension.dart) ||
                  _pubspecNames.contains(p.basename(entity.path))))
            p.normalize(entity.path),
      ];

  /// Whether [path] is a Dart file.
  static bool _isDart(String path) =>
      p.extension(path) == '.${FileExtension.dart}';
}
