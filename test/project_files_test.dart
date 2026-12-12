import 'dart:io';

import 'package:fide/models/file_extension.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_files_');
    for (final path in [
      'lib/main.dart',
      'lib/src/a.dart',
      'README.md',
      'build/out.dart',
      '.dart_tool/x.dart',
      '.git/HEAD',
      'ios/Pods/p.dart',
    ]) {
      File(p.join(project.path, path)).createSync(recursive: true);
    }
  });

  tearDown(() => project.deleteSync(recursive: true));

  List<String> relative(Iterable<FileSystemEntity> entities) => [
    for (final entity in entities) p.relative(entity.path, from: project.path),
  ]..sort();

  test(
    'walk lists the files, leaving tool output and hidden ones out',
    () async {
      expect(
        relative(await const ProjectFileWalker().walk(project.path).toList()),
        [
          'README.md',
          p.join('lib', 'main.dart'),
          p.join('lib', 'src', 'a.dart'),
        ],
      );
    },
  );

  test('walk keeps only the files with the given extension', () async {
    expect(
      relative(
        await const ProjectFileWalker()
            .walk(project.path, extension: FileExtension.dart)
            .toList(),
      ),
      [p.join('lib', 'main.dart'), p.join('lib', 'src', 'a.dart')],
    );
  });

  test('entities lists the folders too', () async {
    expect(
      relative(await const ProjectFileWalker().entities(project.path).toList()),
      containsAll(['ios', 'lib', p.join('lib', 'src')]),
    );
  });

  test('walk throws for a folder that does not exist', () {
    expect(
      const ProjectFileWalker().walk(p.join(project.path, 'missing')).toList(),
      throwsA(isA<FileSystemException>()),
    );
  });

  test(
    'filesIn lists the files directly in a folder with the extension',
    () async {
      for (final path in [
        'l10n/app_en.arb',
        'l10n/.app_fr.arb',
        'l10n/x/app_de.arb',
        'l10n/README.md',
      ]) {
        File(p.join(project.path, path)).createSync(recursive: true);
      }

      final files = await const ProjectFileWalker().filesIn(
        p.join(project.path, 'l10n'),
        extension: FileExtension.arb,
      );

      expect(relative([for (final path in files) File(path)]), [
        p.join('l10n', 'app_en.arb'),
      ]);
      expect(
        await const ProjectFileWalker().filesIn(
          p.join(project.path, 'missing'),
          extension: FileExtension.arb,
        ),
        isEmpty,
      );
    },
  );
}
