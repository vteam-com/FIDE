import 'dart:io';

import 'package:fide/services/file_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

void main() {
  test(
    'restore puts files back and deletes those that did not exist',
    () async {
      final folder = tempDir('file_snapshot');
      final kept = File(p.join(folder.path, 'kept.txt'))
        ..writeAsStringSync('before');
      final added = File(p.join(folder.path, 'added.txt'));

      final snapshot = await FileSnapshot.take([kept.path, added.path]);
      kept.writeAsStringSync('after');
      added.writeAsStringSync('new');
      await snapshot.restore();

      expect(kept.readAsStringSync(), 'before');
      expect(added.existsSync(), isFalse);
      expect(snapshot.contains(added.path), isTrue);
      expect(snapshot.paths, [kept.path, added.path]);
    },
  );
}
