import 'package:fide/models/class_split_result.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/class_split_service.dart';
import 'package:fide/services/class_split_writer.dart';
import 'package:flutter_test/flutter_test.dart';

/// A split of `/p/lib/card.dart` emptying its part `card_state.dart`.
const ClassSplitResult _split = ClassSplitResult(
  files: {'/p/lib/card.dart': 'class Card {}\n'},
  createdFiles: [],
  mergedFiles: {'/p/lib/card_state.dart': '/p/lib/card.dart'},
);

/// A splitter planning [_split], cancelling [cancel] meanwhile when given.
class _FakeSplitter implements ClassSplitService {
  _FakeSplitter([this.cancel]);

  final AiCancelToken? cancel;

  @override
  Future<ClassSplitResult> plan({
    required String projectPath,
    required String filePath,
    bool statesOnly = false,
  }) async {
    cancel?.cancel();
    return _split;
  }
}

void main() {
  test('writes the split through the moves writer, the emptied parts as '
      'its moves, so their tabs follow', () async {
    Map<String, String>? moved;
    Map<String, String>? written;
    final writer = ClassSplitWriter(_FakeSplitter(), (moves, edit) async {
      written = await edit();
      moved = moves;
      return written!;
    });

    final result = await writer.split(
      projectPath: '/p',
      filePath: '/p/lib/card.dart',
    );

    expect(result, same(_split));
    expect(written, _split.files);
    expect(moved, _split.mergedFiles);
  });

  test('a split cancelled once planned throws, writing nothing', () async {
    final cancel = AiCancelToken();
    var wrote = false;
    final writer = ClassSplitWriter(_FakeSplitter(cancel), (moves, edit) async {
      final files = await edit();
      wrote = true;
      return files;
    });

    await expectLater(
      writer.split(
        projectPath: '/p',
        filePath: '/p/lib/card.dart',
        cancel: cancel,
      ),
      throwsA(isA<AiCancelledException>()),
    );
    expect(wrote, isFalse);
  });
}
