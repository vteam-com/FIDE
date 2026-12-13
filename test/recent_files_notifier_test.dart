import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/recent_files_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'open_project_helper.dart';

void main() {
  late Directory project;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    project = Directory.systemTemp.createTempSync('recent');
    addTearDown(() => project.deleteSync(recursive: true));
  });

  /// A container with [project] open.
  ProviderContainer open() {
    final container = ProviderContainer();
    openProjectAt(container, project.path);
    addTearDown(container.dispose);
    return container;
  }

  /// The path of a new file named [name] in [project].
  String file(String name) =>
      (File(p.join(project.path, name))..createSync()).path;

  test('lists the files shown, the most recent first, each once', () async {
    final a = file('a.dart');
    final b = file('b.dart');
    final notifier = open().read(recentFilesProvider.notifier);
    await notifier.visit(a);
    await notifier.visit(b);
    await notifier.visit(a);
    expect(notifier.state, [a, b]);
  });

  test('keeps at most its limit', () async {
    final notifier = open().read(recentFilesProvider.notifier);
    for (var index = 0; index <= AppMetric.recentFilesLimit; index++) {
      await notifier.visit(file('$index.dart'));
    }
    expect(notifier.state, hasLength(AppMetric.recentFilesLimit));
  });

  test(
    'keeps the files across launches, those deleted since left out',
    () async {
      final kept = file('kept.dart');
      final deleted = file('deleted.dart');
      final notifier = open().read(recentFilesProvider.notifier);
      await notifier.visit(kept);
      await notifier.visit(deleted);
      File(deleted).deleteSync();

      final next = open()..read(recentFilesProvider);
      await pumpEventQueue();
      expect(next.read(recentFilesProvider), [kept]);
    },
  );
}
