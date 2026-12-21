import 'dart:io';

import 'package:fide/models/folder_size.dart';
import 'package:fide/models/project_disk_usage.dart';
import 'package:fide/models/pub_cache_gc_report.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/services/disk_usage_reader.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/widget_services/disk_usage_view.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'disk_usage_test_support.dart';

/// What `dart pub cache gc --dry-run` prints, cut short.
const String _dryRun = '''
Found 2 active projects:
* /Users/me/src/app
* /Users/me/.pub-cache/global_packages/lakos
All other projects would need to run `dart pub get` again to work correctly.
Would recover 52 MB.
Would delete:
/Users/me/.pub-cache/hosted-hashes/pub.dev/camera-0.12.2.sha256
/Users/me/.pub-cache/hosted/pub.dev/camera-0.12.2
''';

void main() {
  test('reads what pub cache gc would delete and the projects it keeps', () {
    expect(PubCacheGcReport.pathsIn(_dryRun), [
      '/Users/me/.pub-cache/hosted-hashes/pub.dev/camera-0.12.2.sha256',
      '/Users/me/.pub-cache/hosted/pub.dev/camera-0.12.2',
    ]);
    expect(PubCacheGcReport.projectsIn(_dryRun), 2);
  });

  test('the Flutter SDK holds the Dart SDK it bundles', () {
    expect(FlutterSdk.flutterRootOf(fakeDartSdk), fakeFlutterSdk);
  });

  test('measures every file of a project, by top folder, the largest '
      'first, hidden ones too, without following links', () async {
    final root = await Directory.systemTemp.createTemp('disk_usage');
    addTearDown(() => root.delete(recursive: true));
    void write(String path, int bytes) => File(p.join(root.path, path))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(bytes, 0));
    write('lib/main.dart', 10);
    write('build/app/a.bin', 300);
    write('build/b.bin', 200);
    write('.dart_tool/package_config.json', 40);
    write('pubspec.yaml', 5);
    // Counted where it is, never through the link
    Link(p.join(root.path, 'linked')).createSync(p.join(root.path, 'build'));

    final usage = await const DiskUsageReader().project(root.path);

    expect(
      [for (final folder in usage.folders) (folder.name, folder.bytes)],
      [('build', 500), ('.dart_tool', 40), ('lib', 10)],
    );
    expect(usage.filesBytes, isNot(lessThan(5)));
    expect(usage.totalBytes, usage.filesBytes + 550);
    final sizes = await const DiskUsageReader().sizesOf([
      p.join(root.path, 'lib'),
      p.join(root.path, 'missing'),
    ]);
    expect(sizes.keys, [p.join(root.path, 'lib')]);
  });

  testWidgets('shows the project by top folder, Clean on what builds '
      'write, and the shared folders, pruning the pub cache once '
      'confirmed', (tester) async {
    final pubCache = FakePubCache(
      const PubCacheGcReport(
        paths: ['/pub/hosted/pub.dev/camera-0.12.2'],
        bytes: 52 * megabyte,
        activeProjects: 2,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          ...fakeDiskUsageOverrides(
            project: const ProjectDiskUsage(
              root: '/demo',
              folders: [
                FolderSize('/demo/build', 300 * megabyte),
                FolderSize('/demo/lib', 100 * megabyte),
              ],
              filesBytes: 0,
            ),
            pubCache: pubCache,
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: DiskUsageView())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('This Project · 400.0 MB'), findsOneWidget);
    expect(find.text('300.0 MB · 75%'), findsOneWidget);
    expect(find.text('100.0 MB · 25%'), findsOneWidget);
    // Only what a build writes again offers Clean
    Finder cleanIn(String folder) => find.descendant(
      of: find.ancestor(of: find.text(folder), matching: find.byType(TreeRow)),
      matching: find.byWidgetPredicate(
        (widget) => widget is CompactTextButton && widget.label == 'Clean',
      ),
    );
    expect(cleanIn('build'), findsWidgets);
    expect(cleanIn('lib'), findsNothing);
    expect(find.text('Flutter SDK'), findsOneWidget);
    expect(find.text('Dart SDK'), findsOneWidget);
    // The Dart SDK, inside the Flutter SDK, adds nothing to the total
    expect(find.text('Shared by Every Project · 6.0 MB'), findsOneWidget);
    expect(find.text('2.0 MB · 33% · 52.0 MB unused'), findsOneWidget);

    await tester.tap(find.text('Remove Unused').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Free 52.0 MB'), findsOneWidget);
    expect(find.textContaining('the 2 projects pub knows of'), findsOne);
    expect(pubCache.prunes, 0);

    await tester.tap(find.text('Remove Unused').last);
    await tester.pumpAndSettle();
    expect(pubCache.prunes, 1);
    expect(find.text('Freed 52.0 MB'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    // Measured again: nothing left to remove
    expect(find.text('Remove Unused'), findsNothing);
  });

  testWidgets('scrolls within a pane too short for its folders', (
    tester,
  ) async {
    const folderCount = 25;
    const paneHeight = 300.0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProjectPathProvider.overrideWith((_) => '/demo'),
          ...fakeDiskUsageOverrides(
            project: ProjectDiskUsage(
              root: '/demo',
              folders: [
                for (var i = 0; i < folderCount; i++)
                  FolderSize('/demo/folder$i', megabyte),
              ],
              filesBytes: 0,
            ),
            pubCache: FakePubCache(null),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(height: paneHeight, child: DiskUsageView()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final shared = find.text('Shared by Every Project · 6.0 MB');
    expect(shared.hitTestable(), findsNothing);
    await tester.scrollUntilVisible(shared, paneHeight / 2);
    expect(shared.hitTestable(), findsOneWidget);
  });
}
