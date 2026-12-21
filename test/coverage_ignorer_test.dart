import 'dart:io';

import 'package:fide/services/coverage_ignorer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_ignorer_');

  test('wraps each declaration with its doc comment, once', () async {
    final path = p.join(project().path, 'main.dart');
    File(path).writeAsStringSync('''
/// Starts the app.
void main() {
  run();
}

class App {
  @override
  void build() {}
}
''');

    final planned = await const CoverageIgnorer(reader: diskReader)
        .plan([(path: path, line: 2), (path: path, line: 8)]);

    expect(planned[path], '''
// coverage:ignore-start
/// Starts the app.
void main() {
  run();
}
// coverage:ignore-end

class App {
  // coverage:ignore-start
  @override
  void build() {}
  // coverage:ignore-end
}
''');
    File(path).writeAsStringSync(planned[path]!);
    expect(
      await const CoverageIgnorer(reader: diskReader)
          .plan([(path: path, line: 3)]),
      isEmpty,
    );
  });
}
