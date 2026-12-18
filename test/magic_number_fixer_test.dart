import 'dart:io';

import 'package:fide/models/magic_number_plan.dart';
import 'package:fide/models/magic_number_site.dart';
import 'package:fide/services/magic_number_fixer.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'resolved_code_helper.dart';

/// The project's own package.
const String _packageConfig = '''
{
  "configVersion": 2,
  "packages": [
    {"name": "demo", "rootUri": "../", "packageUri": "lib/"}
  ]
}
''';

/// Types taking numbers, as Flutter's do.
const String _types = '''
class Box {
  const Box({this.width, this.height});

  final double? width;
  final double? height;
}

class Insets {
  const Insets.all(this.value);

  final double value;
}

class Span {
  const Span({this.milliseconds = 0});

  final int milliseconds;
}
''';

/// Numbers in settings, a default, a comparison, a `case` and a sum; the
/// `width` taken by a field, and the `16` of two boxes shared.
const String _screen = '''
import 'types.dart';

part 'screen_part.dart';

final _box = Box(width: 16);

class Screen {
  int _boxWidth = 0;

  Box build() => const Box(width: 16, height: 24);

  Insets padding() => const Insets.all(8);

  Span wait({int times = 3}) => Span(milliseconds: 300 * times);

  bool isLong(int count) => count > 10;

  String grade(int score) => switch (score) {
    -5 => 'low',
    _ => 'other',
  };

  int get boxWidth => _boxWidth;
}
''';

/// A part of the screen's library: its names are the library's.
const String _part = '''
part of 'screen.dart';

Box wide() => const Box(width: 32);
''';

void main() {
  late String project;
  late ReferenceFinder runner;

  void write(String path, String content) => File(p.join(project, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  setUp(() {
    project = Directory.systemTemp
        .createTempSync('magic_numbers_')
        .resolveSymbolicLinksSync();
    write('pubspec.yaml', 'name: demo\npublish_to: none\n');
    write('.dart_tool/package_config.json', _packageConfig);
    write('lib/types.dart', _types);
    write('lib/screen.dart', _screen);
    write('lib/screen_part.dart', _part);
    runner = resolvedCodeOf(project);
  });

  tearDown(() => Directory(project).deleteSync(recursive: true));

  /// The sites of [numbers] in the file at [path], each a line and the
  /// number as written on it.
  List<MagicNumberSite> sitesOf(String path, List<(int, String)> numbers) => [
    for (final (line, value) in numbers)
      MagicNumberSite(p.join(project, path), line, value),
  ];

  Future<MagicNumberPlan> plan(List<MagicNumberSite> sites) =>
      const MagicNumberFixer().plan(project, sites, runner);

  /// The file at [path] once [plan] is made.
  String fixed(MagicNumberPlan plan, String path) => plan.fix.applyTo({
    for (final edited in plan.fix.paths)
      edited: File(p.join(project, edited)).readAsStringSync(),
  }).contents[path]!;

  test('names each number after where it is written, typed as it is '
      'there, declared after the imports', () async {
    final result = await plan([
      ...sitesOf('lib/screen.dart', [
        (5, '16'),
        (10, '16'),
        (10, '24'),
        (12, '8'),
        (14, '3'),
        (14, '300'),
        (16, '10'),
        (19, '5'),
      ]),
    ]);

    expect(result.replaced, 8);
    expect(result.constants, 7);
    expect(result.skipped, isEmpty);
    expect(fixed(result, 'lib/screen.dart'), '''
import 'types.dart';

part 'screen_part.dart';

const double _boxWidth2 = 16;
const double _boxHeight = 24;
const double _insetsAllValue = 8;
const int _defaultTimes = 3;
const int _timesFactor = 300;
const int _countLimit = 10;
const int _gradeValue = -5;

final _box = Box(width: _boxWidth2);

class Screen {
  int _boxWidth = 0;

  Box build() => const Box(width: _boxWidth2, height: _boxHeight);

  Insets padding() => const Insets.all(_insetsAllValue);

  Span wait({int times = _defaultTimes}) => Span(milliseconds: _timesFactor * times);

  bool isLong(int count) => count > _countLimit;

  String grade(int score) => switch (score) {
    _gradeValue => 'low',
    _ => 'other',
  };

  int get boxWidth => _boxWidth;
}
''');
  });

  test('a part names its constants apart from its library', () async {
    final result = await plan([
      ...sitesOf('lib/screen.dart', [(5, '16')]),
      ...sitesOf('lib/screen_part.dart', [(3, '32')]),
    ]);

    // Another value written alike takes the name of its declaration
    expect(fixed(result, 'lib/screen_part.dart'), '''
part of 'screen.dart';

const double _wideBoxWidth = 32;

Box wide() => const Box(width: _wideBoxWidth);
''');
  });

  test('leaves a number no longer on its line', () async {
    final result = await plan(sitesOf('lib/screen.dart', [(6, '16')]));

    expect(result.replaced, 0);
    expect(result.skipped, {MagicNumberFixer.moved: 1});
  });
}
