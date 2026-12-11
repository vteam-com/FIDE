import 'package:fide/services/class_split_service.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:fide/services/file_content_reader.dart';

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
