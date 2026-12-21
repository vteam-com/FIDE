import 'dart:io';

import 'package:fide/services/code_formatter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_process_runner.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_format_');
  late SpyProcessRunner runner;
  late CodeFormatter formatter;

  const unformatted = 'void main(){print(1);}';
  const formatted = 'void main() {\n  print(1);\n}\n';
  const broken = 'void main( {';

  setUp(() {
    runner = SpyProcessRunner();
    formatter = CodeFormatter(runner);
  });

  String path(String name) => p.join(project().path, 'lib', name);

  test('formats many files in place with one dart format run', () async {
    final paths = [path('a.dart'), path('b.dart'), path('c.dart')];
    for (final file in paths) {
      writeFile(file, unformatted);
    }
    File(paths.last).writeAsStringSync(broken);

    await formatter.formatFiles(paths);

    expect(runner.launched, hasLength(1));
    expect(File(paths[0]).readAsStringSync(), formatted);
    expect(File(paths[1]).readAsStringSync(), formatted);
    // A file that can't be formatted keeps its content
    expect(File(paths[2]).readAsStringSync(), broken);
  });

  test('formats many texts with one run, leaving no file behind', () async {
    Directory(p.join(project().path, 'lib')).createSync();
    final contents = {
      path('a.dart'): unformatted,
      path('b.dart'): broken,
      path('c.dart'): unformatted,
    };

    final result = await formatter.formatAllOrKeep(contents);

    expect(runner.launched, hasLength(1));
    expect(result.keys, contents.keys);
    expect(result[path('a.dart')], formatted);
    expect(result[path('b.dart')], broken);
    expect(result[path('c.dart')], formatted);
    // Nothing written to the files, and the copies are gone
    expect(Directory(p.join(project().path, 'lib')).listSync(), isEmpty);
  });

  test('formats JSON in process, and Dart without a folder alone', () async {
    final result = await formatter.formatAllOrKeep({
      path('app_en.arb'): '{"a":1}',
      p.join(project().path, 'missing', 'x.dart'): unformatted,
    });

    expect(result.values, ['{\n  "a": 1\n}', formatted]);
    expect(runner.launched, hasLength(1));
  });
}
