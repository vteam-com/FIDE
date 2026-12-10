import 'dart:io';

import 'package:fide/services/pubspec_sorter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

/// A pubspec whose dependencies and dev dependencies are out of order,
/// with comments above entries, nested entries, blank lines and a
/// comment closing a section.
const String _unsorted = '''
name: demo

dependencies:
  flutter:
    sdk: flutter
  # Pinned by the SDK
  material_color_utilities: 0.13.0
  yaml: 3.1.4
  list_english_words: ^0.2.0

dev_dependencies:

  flutter_test:
    sdk: flutter

  coverage: 1.16.2
  # Lints
  flutter_lints: ^6.0.0 # recommended

# The Flutter section
flutter:
  uses-material-design: true
''';

/// [_unsorted] as fCheck sorts it: the blank line under a section key
/// stays, those between entries that moved go.
const String _sorted = '''
name: demo

dependencies:
  flutter:
    sdk: flutter
  list_english_words: ^0.2.0
  # Pinned by the SDK
  material_color_utilities: 0.13.0
  yaml: 3.1.4

dev_dependencies:

  coverage: 1.16.2
  # Lints
  flutter_lints: ^6.0.0 # recommended
  flutter_test:
    sdk: flutter

# The Flutter section
flutter:
  uses-material-design: true
''';

void main() {
  group('PubspecSorter.sortProject', () {
    late Directory project;

    setUp(() => project = Directory.systemTemp.createTempSync('fide_sort_'));
    tearDown(() => project.deleteSync(recursive: true));

    test('rewrites each unsorted pubspec, its examples too', () async {
      final root = File(p.join(project.path, 'pubspec.yaml'))
        ..writeAsStringSync(_unsorted);
      final example = File(p.join(project.path, 'example', 'pubspec.yaml'))
        ..createSync(recursive: true)
        ..writeAsStringSync(_sorted);
      final started = <String>[];

      final changed = await const PubspecSorter(
        files: diskReader,
        walker: diskWalker,
      ).sortProject(project.path, onFileStart: started.add);

      expect(changed, [root.path]);
      expect(started, [root.path]);
      expect(root.readAsStringSync(), _sorted);
      expect(example.readAsStringSync(), _sorted);
      expect(
        await const PubspecSorter(
          files: diskReader,
          walker: diskWalker,
        ).sortProject(project.path),
        isEmpty,
      );
    });
  });
}
