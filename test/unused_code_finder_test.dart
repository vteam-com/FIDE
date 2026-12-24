import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/unused_code.dart';
import 'package:fide/services/dead_code_remover.dart';
import 'package:fide/services/unused_code_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'resolved_code_helper.dart';
import 'test_files.dart';

/// Story's overlay once its caption went: the constants only the caption
/// read stay, which `dart fix` leaves and `dart analyze` warns about.
const String _overlay = '''
/// Fill alpha of draggable annotation markers.
const double _annotationMarkerAlpha = 0.85;

/// Text size for the panel marker's caption.
const double _markerTagFontSize = 8;

/// Radius of the panel caption corners.
const double _markerTagRadius = 16;

/// Horizontal/vertical padding inside the panel caption.
const List<double> _markerTagPadding = [
  4,
  1,
];

/// The markers' alpha.
double alpha() => _annotationMarkerAlpha;
''';

/// A file holding every other kind of dead code the analyzer reports.
const String _holder = '''
int compute() => 3;

class Holder {
  Holder(this._init) : _list = [], _kept = 1;

  Holder.other() : _init = 0, _list = [], _kept = 2;

  int _init;

  final List<int> _list;

  final int _kept;

  final int _started = compute();

  int get kept => _kept;

  void _never() {}

  int run() {
    var count = 1;
    var spare = 1;
    spare = 2;
    outer:
    for (final value in [count]) {
      if (value > 0) break;
    }
    return 1;
    print('never');
  }
}
''';

/// [path]'s text once [unused]'s removals in it are made.
String _after(String content, UnusedCode unused, String path) =>
    TextEdit.applyAll(content, {
      for (final removal in unused.removals)
        if (removal.path == path) ...removal.cuts,
    });

void main() {
  late String project;

  setUp(() => project = tempPackage('fide_unused_code_'));

  Future<UnusedCode> find() =>
      resolvedCodeOf(project)
          .runResolved((units) => UnusedCodeFinder.findIn(units, project));

  test('removes the constants nothing reads, documentation and all', () async {
    writeFile(p.join(project, 'lib', 'overlay.dart'), _overlay);

    final unused = await find();

    expect(unused.removals.map((removal) => removal.where), [
      'lib/overlay.dart:5 _markerTagFontSize',
      'lib/overlay.dart:8 _markerTagRadius',
      'lib/overlay.dart:11 _markerTagPadding',
    ]);
    expect(unused.kept, isEmpty);
    expect(
      _after(_overlay, unused, 'lib/overlay.dart'),
      '/// Fill alpha of draggable annotation markers.\n'
      'const double _annotationMarkerAlpha = 0.85;\n'
      '\n'
      '\n'
      '\n'
      '\n'
      '/// The markers\' alpha.\n'
      'double alpha() => _annotationMarkerAlpha;\n',
    );
  });

  test('removes a field only set, its initializers and writes, a method '
      'nothing calls, a label and unreachable statements, keeping what '
      'callers or a value need', () async {
    writeFile(p.join(project, 'lib', 'holder.dart'), _holder);

    final unused = await find();
    final after = _after(_holder, unused, 'lib/holder.dart');

    expect(unused.kept, [
      'lib/holder.dart:8 _init: a parameter, which its callers pass',
      'lib/holder.dart:14 _started: its value may do something',
    ]);
    // Both initializers of a constructor going, and its colon with them
    expect(after, contains('Holder(this._init) : _kept = 1;'));
    expect(after, contains('Holder.other() : _init = 0, _kept = 2;'));
    expect(after, isNot(contains('_list')));
    expect(after, isNot(contains('_never')));
    expect(after, isNot(contains('spare')));
    expect(after, isNot(contains('outer:')));
    expect(after, contains('    for (final value in [count]) {'));
    expect(after, isNot(contains('never')));
    expect(after, contains('    return 1;\n  }'));
  });

  test("Remove Dead Code plans the analyzer's findings with fCheck's, "
      'once each', () async {
    writeFile(p.join(project, 'lib', 'overlay.dart'), _overlay);
    writeFile(
      p.join(project, 'lib', 'main.dart'),
      "import 'package:demo/overlay.dart';\n\n"
      'void main() => print(alpha());\n',
    );

    final plan = await DeadCodeRemover.plan(
      project,
      AnalyzeFolder(Directory(project)).analyze(),
      unused: await find(),
    );

    expect(plan.removed, [
      'lib/overlay.dart:5 _markerTagFontSize',
      'lib/overlay.dart:8 _markerTagRadius',
      'lib/overlay.dart:11 _markerTagPadding',
    ]);
    expect(plan.edited.values.single, isNot(contains('_markerTag')));
  });
}
