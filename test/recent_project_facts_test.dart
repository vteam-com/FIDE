import 'dart:io';

import 'package:fide/models/recent_project_facts.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final now = DateTime(2026, 12, 12, 12);

  test('the facts join the version and the last change', () {
    final facts = RecentProjectFacts(
      versionLabel: 'v1.2.0',
      lastModified: now.subtract(const Duration(days: 3)),
    );

    expect(facts.summary(now), 'v1.2.0 · 3 days ago');
    expect(facts.withVersion(null).summary(now), '3 days ago');
    expect(RecentProjectFacts.unknown.summary(now), isNull);
  });

  test('the last change is the newest file, skipped folders left out', () {
    final root = Directory.systemTemp.createTempSync('fide_facts');
    addTearDown(() => root.deleteSync(recursive: true));
    final older = DateTime(2025);
    final newer = DateTime(2026);
    File(p.join(root.path, 'pubspec.yaml'))
      ..writeAsStringSync('name: demo')
      ..setLastModifiedSync(older);
    File(p.join(root.path, 'lib', 'main.dart'))
      ..createSync(recursive: true)
      ..setLastModifiedSync(newer);
    File(p.join(root.path, 'build', 'out.txt')).createSync(recursive: true);

    expect(
      const ProjectFileWalker().lastModified(root.path),
      completion(newer),
    );
  });
}
