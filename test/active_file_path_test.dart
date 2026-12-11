import 'dart:io';

import 'package:fide/models/file_system_item.dart';
import 'package:fide/providers/app_icon_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('a listener of the active file may write providers as a project '
      'closes', () async {
    final folder = Directory.systemTemp.createTempSync('fide_active_file');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File(p.join(folder.path, 'main.dart'))
      ..writeAsStringSync('void main() {}');
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final errors = <Object>[];
    container.listen(
      detailedFilePathProvider,
      (_, _) {},
      onError: (e, _) {
        errors.add(e);
      },
    );
    // As the center panel does: closing the last file shows the overview
    container.listen(activeFilePathProvider, (_, path) {
      container
          .read(centerViewProvider.notifier)
          .set(path == null ? CenterView.overview : null);
    });
    await container.read(openDocumentsProvider.notifier).open(file.path);
    container
        .read(selectedFileProvider.notifier)
        .set(FileSystemItem.fromPath(file.path));
    await Future<void>.delayed(Duration.zero);

    // As unloading the project does, in one frame
    container.read(selectedFileProvider.notifier).set(null);
    container.read(openDocumentsProvider.notifier).closeAll();
    await Future<void>.delayed(Duration.zero);

    expect(errors, isEmpty);
    expect(container.read(centerViewProvider), CenterView.overview);
    expect(container.read(detailedFilePathProvider), isNull);
  });
}
