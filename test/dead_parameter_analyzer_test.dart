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
    {
      "name": "demo",
      "rootUri": "../",
      "packageUri": "lib/",
      "languageVersion": "3.10"
    }
  ]
}
''';

/// Flags never passed, so their defaults decide each condition reading
/// them: an `if` in a block or alone, with or without `else`.
const String _ifs = r'''
void ifs(String a, {bool wide = false, bool tall = true}) {
  if (wide) {
    print(a.toUpperCase());
  }
  if (tall) {
    print(a);
  } else {
    print('short');
  }
  if (a.isEmpty) if (wide) print(a);
  if (a.isNotEmpty) if (tall) print(a); else print('');
}
''';

/// Flags read by `?:`, `!`, `&&` and `||`, one fold holding another's.
const String _logic = r'''
String conditional(String a, {bool loud = false}) =>
    loud ? a.toUpperCase() : a;

bool logic(bool a, {bool on = true, bool off = false}) =>
    (on && a) || (off || a) || !on;

bool both(bool a, {bool off = false}) => off && a;
''';

/// Flags read by collection `if`s: first, middle, last and alone in
/// their collection, one with an `else`.
const String _collections = r'''
List<String> items(String a, {bool extra = false, bool first = true}) => [
  if (first) a,
  if (extra) 'extra',
  'b',
];

List<String> single(String a, {bool extra = false}) => [if (extra) a];

List<String> last(String a, {bool extra = false}) => [a, if (extra) a];

Set<String> elsed(String a, {bool extra = false}) => {if (extra) a else 'y'};
''';

/// Nullable parameters never passed, read by `??`, `== null`, `!= null`
/// and as an argument.
const String _nulls = r'''
String nulls(String a, {String? suffix, int? count, int? size}) {
  final b = a + (suffix ?? '');
  if (null == size) print(b);
  return count != null ? '$b $count' : b;
}

String described(String a, {int? count}) => '$a ${describe(count)}';

String describe(int? n) => '$n';

final int described1 = describe(null).length;
final int described2 = describe(null).length;
''';

/// Reads code can't fold: a null-aware access, an assignment, a collection
/// `if` inside a `for`, a `??` reading `null` first, and two folds of one
/// expression.
const String _unsettled = r'''
int? sized({String? tail}) => tail?.length;

int bump(int a, {int step = 1}) {
  step = step * 2;
  return a + step;
}

List<String> nested(List<String> xs, {bool extra = false}) => [
  for (final x in xs)
    if (extra) x,
];

int? backwards({int? size}) => null ?? size;

bool meet({bool on = true, bool off = false}) => on && off;
''';

/// The enum and class the values below name.
const String _tone = '''
enum Tone { info, warning }

class Point {
  const Point(this.x, this.y);

  final int x;
  final int y;
}
''';

/// Constants a caller names that the functions' files don't import.
const String _consts = '''
import 'tone.dart';

const String separator = ' - ';
const Point origin = Point(0, 0);
''';

/// Functions given values in several forms, by default or by every call.
const String _values = r'''
import 'tone.dart';

String tag(String t, {Tone tone = Tone.info}) => '$t $tone';
String join(List<String> parts, {String by = ', '}) => parts.join(by);
int count(List<String> tags) => tags.length;
int sizes({Map<String, int> map = const {}}) => map.length;
int lists({List<String> tags = []}) => tags.length;
double scaled(double v, {double scale = 1}) => v * scale;
String at({Point p = Point(1, 2)}) => '${p.y}';
int padded(int base, {int pad = 2 + 2}) => base * pad + pad.bitLength;
''';

/// The calls of [_values], each giving one value, and a read of the
/// constant they pass, which keeps its import used once they no longer do.
const String _valueCalls = '''
import 'consts.dart';
import 'values.dart';

const String shown = separator;

final a1 = tag('a', tone: .warning);
final a2 = tag('b', tone: .warning);
final b1 = join(['a'], by: separator);
final b2 = join(['b'], by: separator);
final c1 = count(const []);
final c2 = count(const []);
final d1 = sizes();
final d2 = sizes();
final e1 = lists();
final e2 = lists();
final f1 = scaled(1, scale: 2);
final f2 = scaled(2, scale: 2);
final g1 = at();
final g2 = at();
final h1 = padded(1);
final h2 = padded(2);
''';

/// Functions in a file importing nothing, given values it can't all name.
const String _loose = '''
int prefixed(Object items) => items.hashCode;
int prefixedType(Object items) => items.hashCode;
int shorthand(Object items) => items.hashCode;
int shorthandNew(Object items) => items.hashCode;
int unscoped(Object items) => items.hashCode;
int twoLibraries(Object items) => items.hashCode;
int unseen(Object items) => items.hashCode;
int imported(Object items) => items.hashCode;
void mix(String a, {bool flag = true, String by = ', ', Object tone = 0}) {
  if (flag) {
    print([a, by, tone].join());
  }
}
''';

/// The calls of [_loose].
const String _looseCalls = '''
import 'consts.dart';
import 'consts.dart' as c;
import 'loose.dart';
import 'tone.dart';
import 'tone.dart' as t;

final a1 = prefixed(const [c.origin]);
final a2 = prefixed(const [c.origin]);
final b1 = prefixedType(const t.Point(1, 2));
final b2 = prefixedType(const t.Point(1, 2));
final c1 = shorthand(const <Tone>[.info]);
final c2 = shorthand(const <Tone>[.info]);
final c3 = shorthandNew(const <Point>[.new(1, 2)]);
final c4 = shorthandNew(const <Point>[.new(1, 2)]);
final d1 = unscoped(const [origin]);
final d2 = unscoped(const [origin]);
final e1 = twoLibraries(const [separator, Tone.info]);
final e2 = twoLibraries(const [separator, Tone.info]);
final f1 = unseen(const [origin, Point(1, 2)]);
final f2 = unseen(const [origin, Point(1, 2)]);
final g1 = imported(const [Tone.info]);
final g2 = imported(const [Tone.info]);
void h1() => mix('a', by: separator, tone: Tone.info);
void h2() => mix('b', by: separator, tone: Tone.info);
''';

/// A value written in a string's `$name`, naming a constant its function's
/// file doesn't import.
const String _interpolated = r'''
String quote(String text, {required String mark}) => '$mark$text';
''';

/// The calls of [_interpolated]; `c` keeps `consts.dart` in use once the
/// arguments go, as the fix leaves a caller's import it no longer needs.
const String _interpolatedCalls = '''
import 'consts.dart';
import 'quote.dart';

final a = quote('a', mark: separator);
final b = quote('b', mark: separator);
final c = separator;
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

  /// The files every dead parameter's fix rewrites, as the fix of the
  /// whole report writes them, checked to leave no error nor warning.
  Future<Map<String, String>> fixAll() async {
    final fix = (await analyze()).batch.fix;
    final applied = fix.applyTo({
      for (final path in fix.paths)
        path: File(p.join(project, path)).readAsStringSync(),
    }).contents;
    applied.forEach(write);
    expect(await _problemsIn(project, testDartSdkPath), isEmpty);
    return applied;
  }

  /// Why each parameter of [report] has no fix, by `function parameter`.
  Map<String, String?> refusals(DeadParameterReport report) => {
    for (final dead in report.parameters)
      '${dead.function} ${dead.name}': dead.noFix,
  };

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

  test('true and false pick the branch each `if` takes, unwrapped in a '
      'block, removed when there is none', () async {
    write('lib/ifs.dart', _ifs);
    write(
      'lib/calls.dart',
      "import 'ifs.dart';\n\nvoid a() => ifs('a');\nvoid b() => ifs('b');\n",
    );

    final fixed = await fixAll();

    // The removed `if` leaves its indent, which formatting drops
    expect(
      fixed['lib/ifs.dart'],
      'void ifs(String a) {\n'
      '  \n'
      '  print(a);\n'
      '  if (a.isEmpty) {}\n'
      '  if (a.isNotEmpty) print(a);\n'
      '}\n',
    );
  });

  test('true and false fold `?:`, `!`, `&&` and `||`, the folds inside '
      'the code kept applied to it', () async {
    write('lib/logic.dart', _logic);
    write('lib/calls.dart', '''
import 'logic.dart';

final a1 = conditional('a');
final a2 = conditional('b');
final b1 = logic(true);
final b2 = logic(false);
final c1 = both(true);
final c2 = both(false);
''');

    final fixed = await fixAll();

    expect(fixed['lib/logic.dart'], '''
String conditional(String a) =>
    a;

bool logic(bool a) =>
    (a) || (a);

bool both(bool a) => false;
''');
  });

  test('a collection `if` adds its branch, or leaves its collection with '
      'its separator', () async {
    write('lib/collections.dart', _collections);
    write('lib/calls.dart', '''
import 'collections.dart';

final a1 = items('a');
final a2 = items('b');
final b1 = single('a');
final b2 = single('b');
final c1 = last('a');
final c2 = last('b');
final d1 = elsed('a');
final d2 = elsed('b');
''');

    final fixed = await fixAll();

    expect(fixed['lib/collections.dart'], '''
List<String> items(String a) => [
  a,
  'b',
];

List<String> single(String a) => [];

List<String> last(String a) => [a];

Set<String> elsed(String a) => {'y'};
''');
  });

  test('null settles `??`, `== null` and `!= null`, the reads in the '
      'branch it removes dropped', () async {
    write('lib/nulls.dart', _nulls);
    write('lib/calls.dart', '''
import 'nulls.dart';

final a1 = nulls('a');
final a2 = nulls('b');
final b1 = described('a');
final b2 = described('b');
''');

    final fixed = await fixAll();

    expect(
      fixed['lib/nulls.dart'],
      startsWith(r'''
String nulls(String a) {
  final b = a + ('');
  print(b);
  return b;
}

String described(String a) => '$a ${describe(null)}';
'''),
    );
  });

  test("a read code can't settle keeps its parameter, saying why", () async {
    write('lib/unsettled.dart', _unsettled);
    write('lib/calls.dart', '''
import 'unsettled.dart';

final a1 = sized();
final a2 = sized();
final b1 = bump(1);
final b2 = bump(2);
final c1 = nested(['a']);
final c2 = nested(['b']);
final d1 = backwards();
final d2 = backwards();
final e1 = meet();
final e2 = meet();
''');

    final report = await analyze();

    expect(refusals(report), {
      'sized() tail': "code can't settle `tail?.length` with null",
      'bump() step': 'its function assigns `step`',
      'nested() extra': "a collection `if` code can't remove",
      'backwards() size': "code can't settle `null ?? size`",
      'meet() on': null,
      'meet() off': null,
    });
  });

  test('two folds of one expression are fixed one at a time', () async {
    write('lib/unsettled.dart', _unsettled);
    write(
      'lib/calls.dart',
      "import 'unsettled.dart';\n\nfinal a = meet();\nfinal b = meet();\n",
    );

    final report = await analyze();
    final on = report.parameters.singleWhere((dead) => dead.name == 'on');
    final applied = on.fix!.applyTo({
      for (final path in on.fix!.paths)
        path: File(p.join(project, path)).readAsStringSync(),
    }).contents;

    expect(report.fixes, isEmpty);
    expect(
      applied['lib/unsettled.dart'],
      contains('bool meet({bool off = false}) => off;'),
    );
  });

  test("a value is written as its function's file reads it: const and "
      "its type arguments, a double, a shorthand's type, in parentheses "
      'under an operator, its import added', () async {
    write('lib/tone.dart', _tone);
    write('lib/consts.dart', _consts);
    write('lib/values.dart', _values);
    write('lib/calls.dart', _valueCalls);

    final fixed = await fixAll();

    expect(fixed['lib/values.dart'], r'''
import 'package:demo/consts.dart';
import 'tone.dart';

String tag(String t) => '$t ${Tone.warning}';
String join(List<String> parts) => parts.join(separator);
int count() => const <String>[].length;
int sizes() => const <String, int>{}.length;
int lists() => const <String>[].length;
double scaled(double v) => v * 2.0;
String at() => '${const Point(1, 2).y}';
int padded(int base) => base * (2 + 2) + (2 + 2).bitLength;
''');
  });

  test("a value naming what its function's file can't is refused, saying "
      'why', () async {
    write('lib/tone.dart', _tone);
    write('lib/consts.dart', _consts);
    write('lib/loose.dart', _loose);
    write('lib/calls.dart', _looseCalls);

    final report = await analyze();

    expect(refusals(report), {
      'prefixed() items': 'its value names c through an import prefix',
      'prefixedType() items':
          'its value names t.Point through an import prefix',
      'shorthand() items': 'its value holds a dot shorthand',
      'shorthandNew() items': 'its value holds a dot shorthand',
      'unscoped() items': 'its type is not in scope',
      'twoLibraries() items': "its value names Tone, which its file can't",
      'unseen() items': "its value names Point, which its file can't",
      'imported() items': null,
      'mix() flag': null,
      'mix() by': null,
      'mix() tone': null,
    });
    final fixed = await fixAll();
    expect(
      fixed['lib/loose.dart'],
      allOf(
        startsWith("import 'package:demo/tone.dart';\n"),
        contains('int imported() => const <Tone>[Tone.info].hashCode;'),
        contains('if (flag) {'),
      ),
    );
  });

  test(
    r"a value written in a string's `$name` imports what it names",
    () async {
      write('lib/tone.dart', _tone);
      write('lib/consts.dart', _consts);
      write('lib/quote.dart', _interpolated);
      write('lib/calls.dart', _interpolatedCalls);

      final fixed = await fixAll();

      expect(
        fixed['lib/quote.dart'],
        startsWith("import 'package:demo/consts.dart';\n"),
      );
    },
  );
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
