import 'package:fide/models/class_split_result.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/class_split_service.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:path/path.dart' as p;

/// A [ClassSplitWriter] planning with [splitter] and writing to disk as
/// `ProjectEditor.applyMoves` does, with no open document to follow: the
/// files planned written, then the moved ones deleted.
ClassSplitWriter diskSplitWriter(ClassSplitService splitter) {
  const files = FileContentReader();
  return ClassSplitWriter(splitter, (moves, edit) async {
    final planned = await edit();
    for (final MapEntry(key: path, value: content) in planned.entries) {
      await files.write(path, content);
    }
    for (final path in moves.keys) {
      await files.delete(path);
    }
    return planned;
  });
}

/// A [ClassSplitService] planning each file with [planOf], recording each
/// file it plans, cancelling [cancel] meanwhile when given.
class FakeSplitter implements ClassSplitService {
  /// Plans each file with [planOf], which may throw as a split refused.
  FakeSplitter(this.planOf, {this.cancel});

  /// Plans [result] for any file.
  FakeSplitter.planning(ClassSplitResult result, {AiCancelToken? cancel})
    : this((_) => result, cancel: cancel);

  /// The split of each file, by its path.
  final ClassSplitResult Function(String filePath) planOf;

  /// Cancelled while each file is planned, as by the user.
  final AiCancelToken? cancel;

  /// The name of each file planned, and whether for its States only.
  final List<(String, bool)> planned = [];

  /// The name of each file planned.
  List<String> get plannedNames => [for (final (name, _) in planned) name];

  @override
  Future<ClassSplitResult> plan({
    required String projectPath,
    required String filePath,
    bool statesOnly = false,
  }) async {
    planned.add((p.basename(filePath), statesOnly));
    cancel?.cancel();
    return planOf(filePath);
  }
}
