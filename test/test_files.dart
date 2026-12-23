import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Writes [content] to the file at [path], creating its folders, and
/// returns that file.
File writeFile(String path, String content) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(content);

/// A new temporary folder named after [prefix], its path with symbolic
/// links resolved (macOS's `/var` is `/private/var`), as tools reading it
/// report it.
Directory _createdTempDir(String prefix) => Directory(
  Directory.systemTemp.createTempSync(prefix).resolveSymbolicLinksSync(),
);

/// Deletes [folder] and all it holds, when it still exists.
void _deleteTempDir(Directory folder) {
  if (folder.existsSync()) folder.deleteSync(recursive: true);
}

/// A new temporary folder named after [prefix], created now and deleted
/// when the current test (or, called in `setUpAll`, its group) ends.
Directory tempDir(String prefix) {
  final folder = _createdTempDir(prefix);
  addTearDown(() => _deleteTempDir(folder));
  return folder;
}

/// A new temporary folder named after [prefix] for each test of the
/// enclosing group, deleted after it: read it through the getter returned,
/// within a test or its `setUp`.
Directory Function() useTempDir(String prefix) {
  late Directory folder;
  setUp(() => folder = _createdTempDir(prefix));
  tearDown(() => _deleteTempDir(folder));
  return () => folder;
}
