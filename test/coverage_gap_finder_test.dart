import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_hints.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/declared_class.dart';
import 'package:fide/services/coverage_analyzer.gap_finder.dart';
import 'package:fide/services/widget_kinds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const path = '/app/lib/a.dart';
  const content = '''
void main() {
  run();
}

class Cart {
  int total() {
    return 0;
  }

  /// Never called.
  int unused() {
    return 1;
  }
}

class Card extends StatelessWidget {
  Widget build(BuildContext context) {
    return Text('');
  }
}

class Panel extends StatefulWidget {}

class _PanelState extends State<Panel> {
  void tap() {
    print('');
  }
}
''';
  final unit = parseDart(content).unit;

  test('names each gap after its declaration, a State after its widget, '
      'and sorts them by what closes them', () {
    const finder = CoverageGapFinder(
      CoverageHints(
        deadLines: {
          path: {11},
        },
      ),
    );

    final gaps = finder.gapsOf(path, unit, [2, 7, 12, 18, 26]);

    expect(
      gaps.map((gap) => (gap.name, gap.location.line, gap.ranges, gap.kind)),
      [
        ('main', 1, '2', CoverageGapKind.entryPoint),
        ('Cart.total', 6, '7', CoverageGapKind.untested),
        ('Cart.unused', 11, '12', CoverageGapKind.unused),
        ('Card.build', 17, '18', CoverageGapKind.untestedWidget),
        ('Panel.tap', 25, '26', CoverageGapKind.untestedWidget),
      ],
    );
  });

  test('a widget a test imports is code no test runs', () {
    const finder = CoverageGapFinder(CoverageHints(testedFiles: {path}));

    expect(
      finder.gapsOf(path, unit, [18]).single.kind,
      CoverageGapKind.untested,
    );
  });

  test('every gap of a file nothing imports is unused code', () {
    const finder = CoverageGapFinder(CoverageHints(deadFiles: {path}));

    expect(finder.gapsOf(path, unit, [7, 18]).map((gap) => gap.kind).toSet(), {
      CoverageGapKind.unused,
    });
  });

  test('shows its lines as ranges', () {
    const finder = CoverageGapFinder(CoverageHints());

    final gap = finder.gapsOf(
      path,
      parseDart('int a() {\n\n\n\n\n\n}\n').unit,
      [2, 3, 4, 6],
    );

    expect(gap.single.ranges, '2-4, 6');
  });

  test('tells a widget by the project classes it extends, not its name', () {
    final finder = CoverageGapFinder(
      const CoverageHints(),
      kinds: WidgetKinds(const [
        DeclaredClass('AppCard', superclass: 'StatelessWidget'),
        DeclaredClass('Banner', superclass: 'AppCard'),
      ]),
    );
    final banner = parseDart('''
class Banner extends AppCard {
  Widget build(BuildContext context) {
    return Text('');
  }
}

class WidgetFactory extends Object {
  void make() {}
}
''').unit;

    expect(finder.gapsOf(path, banner, [3, 9]).map((gap) => gap.kind), [
      CoverageGapKind.untestedWidget,
      CoverageGapKind.untested,
    ]);
  });

  test('hints telling the same are equal, so the coverage is not read '
      'again for them', () {
    CoverageHints hints(int deadLine) => CoverageHints(
      deadFiles: {path},
      deadLines: {
        path: {deadLine},
      },
      testedFiles: {path},
    );

    expect(hints(3), hints(3));
    expect(hints(3).hashCode, hints(3).hashCode);
    expect(hints(3), isNot(hints(4)));
    expect(const CoverageHints(), isNot(hints(3)));
  });
}
