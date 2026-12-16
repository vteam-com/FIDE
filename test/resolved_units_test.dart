import 'dart:io';

import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:fide/services/resolved_code_runner.dart';
import 'package:fide/services/resolved_units.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'resolved_code_helper.dart';

/// What a run sees of a file: its resolved result, told apart by
/// identity, and how many compile errors it has.
typedef _Seen = ({int result, int errors});

/// What a run over [units] sees of each Dart file of the folder [lib], by
/// name.
Future<Map<String, _Seen>> _seen(ResolvedUnits units, String lib) async {
  final seen = <String, _Seen>{};
  for (final path in units.dartFilesUnder([lib])) {
    final unit = await units.unitOf(path);
    if (unit == null) continue;
    seen[p.basename(path)] = (
      result: identityHashCode(unit),
      errors: unit.diagnostics
          .where((diagnostic) => diagnostic.severity == Severity.error)
          .length,
    );
  }
  return seen;
}

/// The run seeing each Dart file of [lib], capturing nothing else, as it
/// is sent to the analysis' isolate.
ResolvedAnalysis<Map<String, _Seen>> _seeing(String lib) =>
    (units) => _seen(units, lib);

void main() {
  late String project;
  late String lib;
  late ReferenceFinder runner;

  setUp(() {
    project = Directory.systemTemp
        .createTempSync('resolved_units_')
        .resolveSymbolicLinksSync();
    lib = p.join(project, 'lib');
    runner = resolvedCodeOf(project);
  });
  tearDown(() => Directory(project).deleteSync(recursive: true));

  void write(String path, String content) => File(p.join(project, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  Future<Map<String, _Seen>> run() => runner.runResolved(_seeing(lib));

  test('keeps what no change reaches, resolving again a file changed and '
      'the files depending on it', () async {
    write('lib/base.dart', 'class Base {}\n');
    write('lib/user.dart', "import 'base.dart';\n\nfinal user = Base();\n");
    write('lib/apart.dart', 'final apart = 1;\n');
    final first = await run();

    expect(await run(), first);

    write('lib/base.dart', 'class Base {}\n\nclass Other {}\n');
    final second = await run();

    expect(second['apart.dart'], first['apart.dart']);
    expect(second['base.dart']!.result, isNot(first['base.dart']!.result));
    expect(second['user.dart']!.result, isNot(first['user.dart']!.result));
  });

  test('picks up a file created after a run, which a file imported while '
      'it was missing', () async {
    write('lib/user.dart', "import 'base.dart';\n\nfinal user = Base();\n");
    expect((await run())['user.dart']!.errors, greaterThan(0));

    write('lib/base.dart', 'class Base {}\n');
    final seen = await run();

    expect(seen.keys, containsAll(['base.dart', 'user.dart']));
    expect(seen['user.dart']!.errors, 0);
  });

  test('drops a file deleted since the last run', () async {
    write('lib/base.dart', 'class Base {}\n');
    write('lib/user.dart', "import 'base.dart';\n\nfinal user = Base();\n");
    expect((await run()).keys, containsAll(['base.dart', 'user.dart']));

    File(p.join(lib, 'base.dart')).deleteSync();
    final seen = await run();

    expect(seen.keys, ['user.dart']);
    expect(seen['user.dart']!.errors, greaterThan(0));
  });

  test('builds the analysis again once the package config changes', () async {
    write(
      'lib/user.dart',
      "import 'package:other/o.dart';\n\nfinal o = O();\n",
    );
    write('other/lib/o.dart', 'class O {}\n');
    expect((await run())['user.dart']!.errors, greaterThan(0));

    write('.dart_tool/package_config.json', '''
{
  "configVersion": 2,
  "packages": [
    {"name": "other", "rootUri": "../other/", "packageUri": "lib/"}
  ]
}
''');

    expect((await run())['user.dart']!.errors, 0);
  });
}
