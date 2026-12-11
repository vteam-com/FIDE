import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/file_layout_review.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/class_split_service.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/compile_checker.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_mover.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Applies the Analyzer tab's changes: the Repeated Widget Settings
/// review's fixes and the File Layout review's moves, and the Organized
/// view's Split; its state is the
/// key of the one being written, null while none is.
final analyzerFixControllerProvider =
    NotifierProvider.autoDispose<AnalyzerFixController, Object?>(
      AnalyzerFixController.new,
    );

/// Applies [SourceFix]es, [FileMove]s and class splits to the
/// project's files, one at a time; its state is the key of the one being written, null while none
/// is, the buttons disabled meanwhile.
class AnalyzerFixController extends Notifier<Object?> {
  /// The outcome of a change the user cancelled, before it wrote anything.
  static const String cancelledMessage = 'Cancelled; nothing changed';

  /// Writes the files a fix edits.
  late ApplyEdits _applyEdits;

  /// Writes the files a move or split plans.
  late ApplyMoves _applyMoves;

  /// Formats the files written.
  late CodeFormatter _formatter;

  /// Checks that a fix compiles, when there is one.
  late CompileChecker? _finder;

  /// Plans the moves.
  late FileMover _mover;

  /// Plans the splits.
  late ClassSplitService _splitter;

  /// Reads the files changed.
  late FileContentReader _reader;

  /// Starts with nothing being written.
  @override
  Object? build() {
    final editor = ref.watch(projectEditorProvider);
    _applyEdits = editor.applyEdits;
    _applyMoves = editor.applyMoves;
    _reader = ref.watch(fileContentReaderProvider);
    _formatter = ref.watch(codeFormatterProvider);
    _mover = ref.watch(fileMoverProvider);
    _finder = ref.watch(referenceFinderProvider);
    _splitter = ref.watch(classSplitServiceProvider);
    return null;
  }

  /// Makes [fix]'s edits in the project at [projectPath] and creates its
  /// files, formatting them and the files edited that were formatted; the
  /// outcome counts the places fixed, or says why nothing was, such as a
  /// file edited since the review, one to create already there, or a
  /// Layers issue it would add to [layers], the dependencies between the
  /// files of `lib` in the package [packageName], or a compile error it
  /// would add. While it runs, the state
  /// is [key], or [fix] when null; [task]'s Cancel stops it before it
  /// writes anything.
  Future<ActionOutcome> fix(
    String projectPath,
    SourceFix fix, {
    Object? key,
    ImportGraph layers = const ImportGraph({}),
    String? packageName,
    BlockingTask? task,
  }) => _run(key ?? fix, () async {
    var count = 0;
    await _applyEdits(() async {
      for (final path in fix.created.keys) {
        if (await _reader.exists(p.join(projectPath, path))) {
          throw StateError('$path already exists: pick another name');
        }
      }
      final contents = {
        for (final path in fix.paths)
          path: await _reader.read(p.join(projectPath, path)),
      };
      final applied = fix.applyTo(contents);
      _refuseNewIssues(layers, applied.contents, packageName);
      count = applied.count;
      final files = {
        for (final MapEntry(key: path, value: content)
            in applied.contents.entries)
          p.join(projectPath, path): await _formatted(
            p.join(projectPath, path),
            content,
            before: contents[path],
          ),
      };
      await _finder?.checkCompiles(files, fix.label);
      task?.cancelToken.throwIfCancelled();
      return files;
    });
    return fix.done ?? 'Fixed ${count.count('place')}';
  });

  /// Moves the files of [moves], with their parts, in the project at
  /// [projectPath], whose package is [packageName], pointing every
  /// directive naming them at their new place; the outcome counts the
  /// files moved, or says why none was, such as a file already where one
  /// goes. [moves] are a [FileLayoutPlan]'s, which adds no dependency
  /// cycle. While it runs, the state is [key]; [task]'s Cancel stops it
  /// before it writes or deletes anything.
  Future<ActionOutcome> move(
    String projectPath,
    List<FileMove> moves, {
    required Object key,
    String? packageName,
    BlockingTask? task,
  }) => _run(key, () async {
    final paths = {for (final move in moves) ...move.paths};
    final absolute = ProjectPaths(projectPath).absoluteOf;
    await _applyMoves(
      {
        for (final MapEntry(key: from, value: to) in paths.entries)
          absolute(from): absolute(to),
      },
      () async {
        final files = await _mover.plan(
          projectPath,
          paths,
          packageName: packageName,
        );
        // Thrown, not empty: an empty plan would still delete the files
        task?.cancelToken.throwIfCancelled();
        return files;
      },
    );
    return 'Moved ${moves.length.count('file')}';
  });

  /// Splits the file at [filePath], absolute, in the project at
  /// [projectPath]: makes each widget's public `State` private and moves
  /// every other public class but one into its own file, pointing imports
  /// across the project at them; the part files it empties go. The outcome
  /// summarizes the split, or says why it wasn't made. While it runs, the
  /// state is [key], or [filePath] when null; [task]'s Cancel stops it
  /// before it writes or deletes anything.
  Future<ActionOutcome> split(
    String projectPath,
    String filePath, {
    Object? key,
    BlockingTask? task,
  }) => _run(key ?? filePath, () async {
    // The part files the split empties, filled in once it is planned:
    // they go, their tabs showing the file that took in what they held
    final merged = <String, String>{};
    late final String summary;
    await _applyMoves(merged, () async {
      final result = await _splitter.plan(
        projectPath: projectPath,
        filePath: filePath,
      );
      // Thrown, not empty: nothing is written nor deleted
      task?.cancelToken.throwIfCancelled();
      merged.addAll(result.mergedFiles);
      summary = result.summary;
      return result.files;
    });
    return summary;
  });

  /// Throws when [changed], files' new text by project-relative path,
  /// would add a Layers issue fCheck reports to [before]; checks nothing
  /// when [before] is empty.
  static void _refuseNewIssues(
    ImportGraph before,
    Map<String, String> changed,
    String? packageName,
  ) {
    if (before.edges.isEmpty) return;
    final after = before.updated({
      for (final MapEntry(key: path, value: content) in changed.entries)
        if (p.posix.isWithin(ProjectPaths.libFolder, path)) path: content,
    }, packageName: packageName);
    final added = ImportGraph.compareIssues(
      before.layerIssues,
      after.layerIssues,
    ).added;
    if (added.isNotEmpty) {
      throw StateError(
        'Not fixed: it would add a Layers issue fCheck reports: '
        '${added.first.message}',
      );
    }
  }

  /// Runs [task] with the state at [key], its outcome a success saying
  /// what [task] returns, or the failure it threw.
  Future<ActionOutcome> _run(Object key, Future<String> Function() task) async {
    _update(key);
    try {
      return ActionOutcome.success(await task());
    } on AiCancelledException {
      return const ActionOutcome.info(cancelledMessage);
    } catch (e) {
      return ActionOutcome.failure(ReadableError.describe(e));
    } finally {
      _update(null);
    }
  }

  /// [content], to be written at [path], formatted when the file was
  /// [before] it, or is new; unchanged when it can't be formatted.
  Future<String> _formatted(
    String path,
    String content, {
    String? before,
  }) async {
    if (before != null &&
        await _formatter.formatOrKeep(path, before) != before) {
      return content;
    }
    return _formatter.formatOrKeep(path, content);
  }

  /// Replaces the state with [running], unless the controller was disposed
  /// while a change was pending.
  void _update(Object? running) {
    if (ref.mounted) state = running;
  }
}
