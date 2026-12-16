import 'dart:io';

import 'package:fide/models/source_location.dart';
import 'package:fide/providers/action_guard.dart';
import 'package:fide/models/class_split_result.dart';
import 'package:fide/models/code_category.dart';
import 'package:fide/models/file_layout_review.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/class_split_service.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_mover.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

/// A split of `lib/card.dart` writing it and a new file, emptying a part
/// file.
const ClassSplitResult _split = ClassSplitResult(
  files: {'/p/lib/card.dart': 'class Card {}\n', '/p/lib/deck.dart': ''},
  createdFiles: ['/p/lib/deck.dart'],
  mergedFiles: {'/p/lib/card.state.dart': '/p/lib/card.dart'},
);

/// A [ClassSplitService] planning [result] for any file.
class _FakeSplitter extends ClassSplitService {
  _FakeSplitter(this.result)
    : super(() async => '', const CodeFormatter(ProcessRunner()));

  /// The split planned.
  final ClassSplitResult result;

  @override
  Future<ClassSplitResult> plan({
    required String projectPath,
    required String filePath,
    bool statesOnly = false,
  }) async => result;
}

/// Edits as planned, writing nothing: records into [written] the files a
/// move writes and into [deleted] those it deletes, once the plan is
/// written, as [ProjectEditor.applyMoves] does.
class _RecordingEditor implements ProjectEditor {
  _RecordingEditor(this.written, this.deleted);

  final List<String> written;
  final List<String> deleted;

  @override
  Future<Map<String, String>> applyEdits(
    Future<Map<String, String>> Function() edit,
  ) => edit();

  @override
  Future<Map<String, String>> applyMoves(
    Map<String, String> moves,
    Future<Map<String, String>> Function() edit,
  ) async {
    final files = await edit();
    written.addAll(files.keys);
    deleted.addAll(moves.keys);
    return files;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A controller splitting with [_split] and moving the Dart files
/// [listDartFiles] lists, recording into [written] the files it writes and
/// into [deleted] those it deletes.
AnalyzerFixController _splitting(
  List<String> written,
  List<String> deleted, {
  Future<List<String>> Function(String projectPath)? listDartFiles,
}) {
  final container = ProviderContainer(
    overrides: [
      projectEditorProvider.overrideWithValue(
        _RecordingEditor(written, deleted),
      ),
      fileContentReaderProvider.overrideWithValue(const FileContentReader()),
      codeFormatterProvider.overrideWithValue(
        const CodeFormatter(ProcessRunner()),
      ),
      classSplitServiceProvider.overrideWithValue(_FakeSplitter(_split)),
      fileMoverProvider.overrideWithValue(
        FileMover(
          listDartFiles: listDartFiles ?? (_) async => const [],
          reader: diskReader,
        ),
      ),
      referenceFinderProvider.overrideWithValue(null),
    ],
  );
  addTearDown(container.dispose);
  container.listen(analyzerFixControllerProvider, (_, _) {});
  return container.read(analyzerFixControllerProvider.notifier);
}

void main() {
  test('a split writes its files, deletes the parts it empties and says '
      'what it did', () async {
    final written = <String>[];
    final deleted = <String>[];
    final controller = _splitting(written, deleted);

    final outcome = await controller.split('/p', '/p/lib/card.dart');

    expect(outcome.tone, StatusTone.success);
    expect(outcome.message, _split.summary);
    expect(written, _split.files.keys);
    expect(deleted, _split.mergedFiles.keys);
  });

  test('a split cancelled once planned writes and deletes nothing', () async {
    final written = <String>[];
    final deleted = <String>[];
    final controller = _splitting(written, deleted);

    final outcome = await controller.split(
      '/p',
      '/p/lib/card.dart',
      task: BlockingTask('Splitting')..cancel(),
    );

    expect(outcome.message, ActionGuard.cancelledMessage);
    expect(outcome.tone, StatusTone.info);
    expect(written, isEmpty);
    expect(deleted, isEmpty);
  });

  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_analyzer_fix_');
    File(p.join(project.path, 'lib', 'card.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('class Card {}\n');
  });
  tearDown(() => project.deleteSync(recursive: true));

  test('a move cancelled once planned writes and deletes nothing', () async {
    final written = <String>[];
    final deleted = <String>[];
    final controller = _splitting(
      written,
      deleted,
      listDartFiles: (projectPath) async => [
        p.join(projectPath, 'lib', 'card.dart'),
      ],
    );
    final task = BlockingTask('Moving')..cancel();

    final outcome = await controller.move(
      project.path,
      const [
        FileMove(
          category: CodeCategory.widgets,
          location: SourceLocation('lib/card.dart', 1),
          target: 'lib/widgets/card.dart',
          name: 'Card',
        ),
      ],
      key: 'move',
      task: task,
    );

    expect(outcome.message, ActionGuard.cancelledMessage);
    expect(outcome.tone, StatusTone.info);
    expect(written, isEmpty);
    expect(deleted, isEmpty);
  });
}
