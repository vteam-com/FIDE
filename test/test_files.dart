import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Writes [content] to the file at [path], creating its folders, and
/// returns that file.
File writeFile(String path, String content) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(content);

/// A new temporary folder named after [prefix] for each test of the
/// enclosing group, deleted after it: read it through the getter returned,
/// within a test or its `setUp`.
Directory Function() useTempDir(String prefix) {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync(prefix));
  tearDown(() {
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });
  return () => folder;
}
