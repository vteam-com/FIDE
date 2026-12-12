import 'dart:io';
import 'dart:isolate';

import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/package_inline_plan.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:fide/services/class_splitter.dart';
import 'package:fide/services/file_snapshot.dart';
import 'package:fide/services/package_inline_planner.dart';
import 'package:fide/services/package_usage_analyzer.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/source_writer.dart';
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
    task.report('Planning the copy of $package…');
    final plan = await Isolate.run(() {
      final usage = const PackageUsageAnalyzer().analyze(projectPath, package);
      if (usage == null) {
        throw PackageInlineException('$package is not resolved: run pub get.');
      }
      return const PackageInlinePlanner().plan(projectPath, usage);
    });
    if (task.isCancelled) return null;
    task.report('Checking the copy compiles…');
    final checked = await _writer.checked(plan.dartFiles, 'Inlining $package');
    if (task.isCancelled) return null;
    final snapshot = await FileSnapshot.take([
      ...checked.keys,
      plan.license.key,
    ]);
    task.report(
      'Writing the copy into ${_relative(plan.folder, projectPath)}…',
    );
    await _writer.write(checked);
    await File(plan.license.key).writeAsString(plan.license.value);
    task.report('Removing $package and running flutter pub get…');
    try {
      await _maintenance.removeDependencies(projectPath, [package]);
    } on MaintenanceException {
      await snapshot.restore();
      rethrow;
    }
    // Their import of the package, now of the copy, sorts elsewhere
    await _writer.tidy(plan.edited.keys, codes: const {_directivesOrdering});
    await _reloadWritten(plan.edited.keys);
    final split = await _split(projectPath, plan, task);
    task.report('Fitting the copy to the project\'s lints…');
    await _writer.tidy([plan.folder], codes: const {});
    return ActionOutcome.success(
      'Inlined $package: ${plan.lines.count(AppStrings.lineNoun)} in '
      '${_relative(plan.folder, projectPath)}'
      '${split == 0 ? '' : ', ${split.count(AppStrings.fileNoun)} split to one class each'}'
      ', and removed it from pubspec.yaml',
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
      task.report('Splitting ${p.basename(path)}…');
      try {
        await _splitter.split(projectPath: projectPath, filePath: path);
        split++;
      } on ClassSplitException {
        // One class already, or nothing it can move safely: left as is
      }
    }
    return split;
  }

  /// [path] relative to the project at [projectPath].
  static String _relative(String path, String projectPath) =>
      p.relative(path, from: projectPath);
}
