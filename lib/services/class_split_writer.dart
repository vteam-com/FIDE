import 'package:fide/models/class_split_result.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/class_split_service.dart';

/// Writes a project-wide edit moving files, as `ProjectEditor.applyMoves`
/// does: the open documents saved first, the files the edit returns
/// written, then each file of the moves, by its current absolute path,
/// deleted, a tab showing one following it to its new path. The moves
/// are read once the edit has run, so the edit may fill them as it plans.
typedef MovesWriter = Future<Map<String, String>> Function(
  Map<String, String> moves,
  Future<Map<String, String>> Function() edit,
);

/// The one way a class split reaches the disk, for the Organized view's
/// Split and the Split Classes and Fix States quick fixes alike: plans
/// the split of a file with a [ClassSplitService], then writes it through
/// a [MovesWriter], so the open tabs of the part files it empties follow
/// the file that took in what they held.
class ClassSplitWriter {
  /// Creates the writer planning with [_splitter] and writing with
  /// [_writeMoves], such as `ProjectEditor.applyMoves`.
  const ClassSplitWriter(this._splitter, this._writeMoves);

  final ClassSplitService _splitter;

  final MovesWriter _writeMoves;

  /// Splits the file at [filePath], absolute, in the project at
  /// [projectPath], only its widgets' `State`s when [statesOnly], and
  /// writes the split; returns what it did. Throws an
  /// [AiCancelledException], writing nothing, when [cancel] is cancelled
  /// once it is planned, and what the planning throws, such as a
  /// `ClassSplitException` when it can't be done safely.
  Future<ClassSplitResult> split({
    required String projectPath,
    required String filePath,
    bool statesOnly = false,
    AiCancelToken? cancel,
  }) async {
    // The part files the split empties, filled in once it is planned:
    // they go, their tabs showing the file that took in what they held
    final merged = <String, String>{};
    late final ClassSplitResult result;
    await _writeMoves(merged, () async {
      result = await _splitter.plan(
        projectPath: projectPath,
        filePath: filePath,
        statesOnly: statesOnly,
      );
      // Thrown, not empty: nothing is written nor deleted
      cancel?.throwIfCancelled();
      merged.addAll(result.mergedFiles);
      return result.files;
    });
    return result;
  }
}
