import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:analyzer/error/error.dart';
import 'package:fide/models/dead_parameter.dart';
import 'package:fide/models/dead_parameter_issues.dart';
import 'package:fide/models/dead_parameter_kind.dart';
import 'package:fide/models/dead_parameter_report.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/dead_parameter_analyzer.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'resolved_code_helper.dart';

/// Helpers whose parameters every call gives one value: a separator always
/// the same constant, a flag and a count never passed, a positional
/// padding always 4; and one value read in a string, one in a field.
const String _format = '''
const String separator = ' · ';

String join(List<String> parts, {String by = ', ', bool trim = false}) {
  final items = trim ? parts.map((part) => part.trim()) : parts;
  return items.join(by);
}

String label(String name, {int? count}) {
  if (count != null) {
    return '\$name (\$count)';
  }
  return name;
}

int width(int base, int padding) => base + padding * 2;

String greet(String name, {String greeting = 'Hello'}) => '\$greeting \$name';

class Badge {
  const Badge(this.text, {this.large = false, this.tone});

  final String text;
  final bool large;
  final String? tone;

  String render() => large ? text.toUpperCase() : text;
}
''';

/// The calls: each helper's parameters given one value, but `tone`, which
/// a test varies, and `run`, passed as a value, whose calls may hide.
const String _uses = '''
import 'format.dart';

String a() => join(['a'], by: separator);
String b() => join(['b'], by: separator);
String c() => label('x');
int d() => width(10, 4);
int e() => width(20, 4);
String f() => greet('Ada');
Badge g() => const Badge('g');
Badge h() => const Badge('h');

void run([int times = 1]) {
  for (var i = 0; i < times; i++) {}
}

final void Function() later = run;
''';

/// Calls hidden from code: an override, which its base's calls reach, and
/// a parameter its function never reads, fCheck's dead code finding.
const String _hidden = '''
abstract class Shape {
  double area({double scale = 1});
}

class Square extends Shape {
  @override
  double area({double scale = 1}) => scale * scale;
}

double measure(Shape shape) => shape.area() + shape.area();

void log(String message, {int level = 0}) {}

void logBoth() {
  log('a');
  log('b');
}

// ignore: fcheck_dead_parameter
String quoted(String text, {String mark = '"'}) => '\$mark\$text\$mark';

String q() => quoted('q');
''';

/// A test passing the Badge another tone: a seam it uses.
const String _test = '''
import 'package:demo/format.dart';

void main() {
  const Badge('t', tone: 'warning');
}
''';

/// The package configuration naming the demo package.
const String _packageConfig = '''
{
  "configVersion": 2,
  "packages": [
    {"name": "demo", "rootUri": "../", "packageUri": "lib/"}
  ]
}
''';

void main() {
  late String project;
  late ReferenceFinder runner;

  void write(String path, String content) => File(p.join(project, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  setUp(() {
    project = Directory.systemTemp
        .createTempSync('dead_parameter_')
        .resolveSymbolicLinksSync();
    write('pubspec.yaml', 'name: demo\npublish_to: none\n');
    write('.dart_tool/package_config.json', _packageConfig);
    runner = resolvedCodeOf(project);
  });

  tearDown(() => Directory(project).deleteSync(recursive: true));

  Future<DeadParameterReport> analyze() =>
      const DeadParameterAnalyzer().analyze(project, runner);

  test('a later run sees the files changed since, and the declarations '
      'they moved', () async {
    write(
      'lib/greet.dart',
      "String greet(String name, {String greeting = 'Hello'}) =>\n"
          "    '\$greeting \$name';\n",
    );
    write(
      'lib/uses.dart',
      "import 'greet.dart';\n\nfinal a = greet('a');\nfinal b = greet('b');\n",
    );
    final dead = "greet() greeting neverPassed 'Hello'";
    expect((await analyze()).parameters.map(_describe), [dead]);

    write(
      'lib/uses.dart',
      "import 'greet.dart';\n\nfinal a = greet('a');\n"
          "final b = greet('b', greeting: 'Hi');\n",
    );
    expect((await analyze()).parameters, isEmpty);

    // The declaration moves down: its callers, unchanged, still reach it
    write(
      'lib/greet.dart',
      "// Greetings.\n\nString greet(String name, {String greeting = 'Hello'}) "
          "=>\n    '\$greeting \$name';\n",
    );
    write(
      'lib/uses.dart',
      "import 'greet.dart';\n\nfinal a = greet('a');\nfinal b = greet('b');\n",
    );
    final moved = (await analyze()).parameters;
    expect(moved.map(_describe), [dead]);
    expect(moved.single.location.line, 3);

    File(p.join(project, 'lib', 'uses.dart')).deleteSync();
    write(
      'lib/more.dart',
      "import 'greet.dart';\n\nfinal c = greet('c', greeting: 'Hey');\n"
          "final d = greet('d', greeting: 'Yo');\n",
    );
    expect((await analyze()).parameters, isEmpty);
  });

  test('finds the parameters every call gives one value', () async {
    write('lib/format.dart', _format);
    write('lib/uses.dart', _uses);
    write('lib/hidden.dart', _hidden);
    write('test/badge_test.dart', _test);

    final report = await analyze();

    expect(
      {for (final dead in report.parameters) _describe(dead)},
      {
        'join() by sameValue separator',
        'join() trim neverPassed false',
        'label() count neverPassed null',
        'width() padding sameValue 4',
        "greet() greeting neverPassed 'Hello'",
        'Badge() large neverPassed false',
      },
    );
    expect(report.removable, hasLength(report.parameters.length));
    final issue = report.issue(project)!;
    expect(issue.title, DeadParameterIssues.title);
    expect(issue.quickFixes, [QuickFix.removeDeadParameters]);
    expect(issue.aiVerb, isNull);
  });

  test('its fix removes them and leaves the code clean', () async {
    write('lib/format.dart', _format);
    write('lib/uses.dart', _uses);
    write('test/badge_test.dart', _test);

    final batch = (await analyze()).batch;
    expect(batch.deferred, 0);
    final fix = batch.fix;
    final applied = fix.applyTo({
      for (final path in fix.paths)
        path: File(p.join(project, path)).readAsStringSync(),
    });
    applied.contents.forEach(write);

    expect(await _problemsIn(project, testDartSdkPath), isEmpty);
    final format = File(p.join(project, 'lib/format.dart')).readAsStringSync();
    expect(format, contains('String join(List<String> parts) {'));
    expect(format, contains('final items = parts;'));
    expect(format, contains('return items.join(separator);'));
    expect(format, isNot(contains('count')));
    expect(format, contains('int width(int base) => base + 4 * 2;'));
    expect(format, contains(r"=> '${'Hello'} $name';"));
    expect(
      format,
      contains("const Badge(this.text, {this.tone}) : large = false;"),
    );
    final uses = File(p.join(project, 'lib/uses.dart')).readAsStringSync();
    expect(uses, contains("join(['a'])"));
    expect(uses, contains('width(10)'));
  });

  test('each parameter is removed alone, its siblings kept', () async {
    write('lib/format.dart', _format);
    write('lib/uses.dart', _uses);

    final report = await analyze();
    final by = report.parameters.singleWhere(
      (dead) => dead.function == 'join()' && dead.name == 'by',
    );
    final fix = by.fix!;
    expect(fix.label, 'Remove Parameter');
    expect(fix.done, 'Removed by from join()');
    expect(
      report
          .issue(project)!
          .findings
          .singleWhere((finding) => finding.text.startsWith('join() · by'))
          .fix,
      same(fix),
    );
    final applied = fix.applyTo({
      for (final path in fix.paths)
        path: File(p.join(project, path)).readAsStringSync(),
    });
    applied.contents.forEach(write);

    expect(await _problemsIn(project, testDartSdkPath), isEmpty);
    final format = File(p.join(project, 'lib/format.dart')).readAsStringSync();
    expect(
      format,
      contains('String join(List<String> parts, {bool trim = false}) {'),
    );
    expect(format, contains('return items.join(separator);'));
    final uses = File(p.join(project, 'lib/uses.dart')).readAsStringSync();
    expect(uses, contains("join(['a'])"));
  });

  test('a package\'s public API is never judged', () async {
    write('pubspec.yaml', 'name: demo\n');
    write('lib/demo.dart', "export 'src/shown.dart';\n");
    write('lib/src/shown.dart', '''
int shown(int value, {int step = 1}) => value + step;
int a() => shown(1);
''');
    write('lib/src/hidden.dart', '''
int hidden(int value, {int step = 1}) => value + step;
int b() => hidden(1);
''');

    final report = await analyze();

    expect(report.parameters.map(_describe), ['hidden() step neverPassed 1']);
  });

  test('one pass fixes the functions whose changes meet no other\'s', () {
    SourceFix fix(int offset) =>
        SourceFix('', [SourceEdit('lib/a.dart', offset, 'abc', '')]);
    DeadParameter parameter(String key, int offset) => DeadParameter(
      name: 'p',
      function: '$key()',
      location: const SourceLocation('lib/a.dart', 1),
      kind: DeadParameterKind.neverPassed,
      value: 'null',
      callCount: 1,
      functionKey: key,
      fix: fix(offset),
    );
    final report = DeadParameterReport(
      parameters: [parameter('a', 0), parameter('b', 2), parameter('c', 10)],
      fixes: {'a': fix(0), 'b': fix(2), 'c': fix(10)},
    );

    final batch = report.batch;

    expect(batch.functions, 2);
    expect(batch.parameters, 2);
    expect(batch.deferred, 1);
    expect(batch.fix.edits.map((edit) => edit.offset), [0, 10]);
  });

  test('a fix whose value its file can\'t name says why', () async {
    write('lib/a.dart', '''
int scaled(int value, {required int by}) => value * by;
''');
    write('lib/b.dart', '''
import 'a.dart';

const int _twice = 2;
int b1() => scaled(1, by: _twice);
int b2() => scaled(2, by: _twice);
''');

    final dead = (await analyze()).parameters.single;

    expect(dead.kind, DeadParameterKind.sameValue);
    expect(dead.noFix, contains('_twice'));
  });
}

/// [dead] as the tests compare it: its function, name, kind and value.
String _describe(DeadParameter dead) =>
    '${dead.function} ${dead.name} ${dead.kind.name} ${dead.value}';

/// The errors and warnings of the project at [project], resolved against
/// the Dart SDK at [sdkPath].
Future<List<Diagnostic>> _problemsIn(String project, String sdkPath) async {
  final collection = AnalysisContextCollection(
    includedPaths: [p.join(project, 'lib'), p.join(project, 'test')],
    sdkPath: sdkPath,
  );
  final problems = <Diagnostic>[];
  for (final context in collection.contexts) {
    for (final path in context.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart')) continue;
      final result = await context.currentSession.getErrors(path);
      if (result is ErrorsResult) {
        problems.addAll(
          result.diagnostics.where(
            (problem) =>
                problem.diagnosticCode.severity != DiagnosticSeverity.INFO,
          ),
        );
      }
    }
  }
  return problems;
}
