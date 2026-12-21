import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_inline_plan.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:fide/services/class_splitter.dart';
import 'package:fide/services/file_snapshot.dart';
import 'package:fide/services/package_inline_planner.dart';
import 'package:fide/services/package_usage_analyzer.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/source_writer.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Inlines a package into the project, by code alone, one step at a
/// time under a [BlockingTask]: plans the copy of the code the project
/// reaches ([PackageInlinePlanner]), checks it compiles, writes it with
/// the package's license and points the project's imports at it, removes
/// the package from pubspec.yaml and gets the others, then fits the copy
/// to the project: one class per file (Split Classes), then the fixes its
/// lints offer. The files are put back as they were when pub fails.
class PackageInliner {
  /// Creates the inliner writing Dart files through [_writer], removing
  /// the dependency through [_maintenance], splitting the copy's files
  /// through [_splitter] and reloading the open files it rewrote with
  /// [_reloadWritten].
  const PackageInliner(
    this._writer,
    this._maintenance,
    this._splitter,
    this._reloadWritten,
  );

  final Future<void> Function(Iterable<String> paths) _reloadWritten;

  /// The lint sorting imports, whose fix the files pointed at the copy
  /// get.
  static const String _directivesOrdering = 'directives_ordering';

  final SourceWriter _writer;

  final ProjectMaintenanceService _maintenance;

  final ClassSplitWriter _splitter;

  static final Logger _logger = Logger('PackageInliner');

  /// Inlines [package] into the project at [projectPath], reporting each
  /// step to [task] and stopping, before writing anything, when it is
  /// cancelled; returns how it went, null when cancelled.
  ///
  /// Throws a [PackageInlineException] when the package can't be inlined,
  /// what [SourceWriter.checked] throws when the copy doesn't compile, and
  /// a [MaintenanceException] when pub fails, the files then put back.
  Future<ActionOutcome?> inline(
    String projectPath,
    String package,
    BlockingTask task,
  ) async {
    task.report(PackageStrings.planningTheCopyOfPackage(package));
    final plan = await Isolate.run(() {
      final usage = const PackageUsageAnalyzer().analyze(projectPath, package);
      if (usage == null) {
        throw PackageInlineException(
          PackageStrings.packageIsNotResolvedRunPub(package),
        );
      }
      return const PackageInlinePlanner().plan(projectPath, usage);
    });
    if (task.isCancelled) return null;
    task.report(PackageStrings.checkingTheCopyCompiles);
    final checked = await _writer.checked(
      plan.dartFiles,
      PackageStrings.inliningPackage(package),
    );
    if (task.isCancelled) return null;
    final snapshot = await FileSnapshot.take([
      ...checked.keys,
      plan.license.key,
    ]);
    task.report(
      PackageStrings.writingTheCopyIntoFolder(
        ProjectPaths(projectPath).relativeOf(plan.folder),
      ),
    );
    await _writer.write(checked);
    await File(plan.license.key).writeAsString(plan.license.value);
    task.report(PackageStrings.removingPackageAndRunningFlutterPub(package));
    try {
      await _maintenance.removeDependencies(projectPath, [package]);
    } on MaintenanceException {
      await snapshot.restore();
      await _removeEmptyFolders(plan.folder);
      rethrow;
    }
    // Their import of the package, now of the copy, sorts elsewhere
    await _writer.tidy(plan.edited.keys, codes: const {_directivesOrdering});
    await _reloadWritten(plan.edited.keys);
    final split = await _split(projectPath, plan, task);
    await _headCopies(plan);
    task.report(PackageStrings.fittingTheCopyToThe);
    await _tidyCopy(plan);
    return ActionOutcome.success(
      PackageStrings.inlinedPackage(
        package,
        plan.lines.count(AppStrings.lineNoun),
        ProjectPaths(projectPath).relativeOf(plan.folder),
        split == 0
            ? ''
            : PackageStrings.filesSplitToOneClassEach(
                split.count(AppStrings.fileNoun),
              ),
      ),
    );
  }

  /// Splits each file of [plan]'s copy holding several public classes, as
  /// Split Classes does, reporting to [task]; returns how many it split.
  /// A file Split Classes refuses, such as one with a class already, is
  /// left as it is.
  Future<int> _split(
    String projectPath,
    PackageInlinePlan plan,
    BlockingTask task,
  ) async {
    var split = 0;
    for (final path in plan.copies.keys) {
      if (task.isCancelled) break;
      task.report(PackageStrings.splittingPath(p.basename(path)));
      try {
        await _splitter.split(projectPath: projectPath, filePath: path);
        split++;
      } on ClassSplitException catch (e) {
        // One class already, or nothing it can move safely: left as is
        _logger.fine('Left ${p.basename(path)} as is: ${e.message}');
      } on StateError catch (e) {
        // The split would not compile: the package is gone already, so
        // the copy stays as written rather than the inline failing
        _logger.info('Left ${p.basename(path)} as is: ${e.message}');
      } on FileSystemException catch (e) {
        // Moved by an earlier split
        _logger.info('Left ${p.basename(path)} as is: $e');
      }
    }
    return split;
  }

  /// Applies every fix the project's lints offer to [plan]'s copy; one
  /// that fails leaves the copy as it is, the package being gone already.
  Future<void> _tidyCopy(PackageInlinePlan plan) async {
    try {
      await _writer.tidy([plan.folder], codes: const {});
    } on ProcessException catch (e) {
      _logger.info('Left the copy of ${plan.package} untidied: $e');
    } on IOException catch (e) {
      _logger.info('Left the copy of ${plan.package} untidied: $e');
    }
  }

  /// Heads each Dart file of [plan]'s copy lacking it, such as those Split
  /// Classes made, with where it came from.
  static Future<void> _headCopies(PackageInlinePlan plan) async {
    for (final path in const ProjectFileWalker().dartFilesSync(plan.folder)) {
      final file = File(path);
      final content = await file.readAsString();
      if (!content.startsWith(plan.header)) {
        await file.writeAsString(plan.header + content);
      }
    }
  }

  /// Deletes [folder], the copy's, and the folders holding it up to
  /// `lib`, when the files put back left them empty.
  static Future<void> _removeEmptyFolders(String folder) async {
    if (!Directory(folder).existsSync()) return;
    final emptied = [
      for (final entity in Directory(folder).listSync(recursive: true))
        if (entity is Directory) entity.path,
    ]..sort((a, b) => b.length.compareTo(a.length));
    for (final path in [...emptied, folder, p.dirname(folder)]) {
      final directory = Directory(path);
      if (directory.existsSync() && directory.listSync().isEmpty) {
        await directory.delete();
      }
    }
  }
}
