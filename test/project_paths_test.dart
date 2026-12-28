import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/project_paths.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProjectPaths.ensureCleanable', () {
    const paths = ProjectPaths('/src/app');

    test('refuses the project the app was built from', () {
      expect(
        () => paths.ensureCleanable(
          '/src/app/build/macos/Build/Products/Debug/App.app/Contents/MacOS/App',
        ),
        throwsA(isA<String>()),
      );
    });

    test('allows other projects', () {
      expect(
        () => paths.ensureCleanable('/Applications/App.app/App'),
        returnsNormally,
      );
      expect(
        () => paths.ensureCleanable('/src/app2/build/App'),
        returnsNormally,
      );
    });
  });

  test('platformDir is the platform folder in the project', () {
    expect(
      const ProjectPaths('/src/app').platformDir(FlutterPlatform.ios),
      '/src/app/ios',
    );
  });

  test('renamed follows a file or folder to its new place', () {
    String? renamed(String path) =>
        ProjectPaths.renamed(path, from: '/app/lib/old', to: '/app/lib/new');

    expect(renamed('/app/lib/old'), '/app/lib/new');
    expect(renamed('/app/lib/old/a/b.dart'), '/app/lib/new/a/b.dart');
    expect(renamed('/app/lib/older.dart'), isNull);
  });

  test('besideTest names a file after a test, with another ending', () {
    expect(
      ProjectPaths.besideTest('/app/test/a_test.dart', '_more_test.dart'),
      '/app/test/a_more_test.dart',
    );
  });
}
