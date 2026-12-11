import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/preview_controller.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'open_project_helper.dart';

/// Reads every file as code without previews, recording the paths read.
class _RecordingReader extends FileContentReader {
  final List<String> reads = [];

  @override
  Future<String> read(String filePath) async {
    reads.add(filePath);
    return 'class A {}\n';
  }
}

/// The Dart file [name] of the project at `/p`.
FileSystemItem _file(String name) => FileSystemItem(
  path: '/p/lib/$name',
  name: name,
  type: ProjectNodeType.file,
  size: 0,
  modified: DateTime(2026),
);

void main() {
  late ProviderContainer container;
  late _RecordingReader reader;

  setUp(() {
    reader = _RecordingReader();
    container = ProviderContainer(
      overrides: [fileContentReaderProvider.overrideWithValue(reader)],
    );
    openProjectAt(container, '/p');
    container.read(previewControllerProvider);
  });

  tearDown(() => container.dispose());

  /// Selects each of [names] in turn, as clicking through files does.
  void select(List<String> names) {
    for (final name in names) {
      container.read(selectedFileProvider.notifier).set(_file(name));
    }
  }

  test('clicking through files shows only the last one', () async {
    select(['a.dart', 'b.dart', 'c.dart']);
    await pumpEventQueue();

    expect(reader.reads, ['/p/lib/c.dart']);
  });

  test('jobs queued for a project closed meanwhile never run', () async {
    select(['a.dart']);
    openProjectAt(container, '/q');
    // Rebuilt for the new project, as the panel watching it does at once
    container.read(previewControllerProvider);
    await pumpEventQueue();

    // Only the new project's own job reads the selection, once
    expect(reader.reads, ['/p/lib/a.dart']);
  });
}
