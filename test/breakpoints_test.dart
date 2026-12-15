import 'package:fide/models/breakpoints.dart';
import 'package:fide/models/source_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toggling adds a breakpoint, then removes it', () {
    final added = const Breakpoints().toggled('/p/lib/a.dart', 3);

    expect(added.linesOf('/p/lib/a.dart'), {3});
    expect(added.count, 1);

    final removed = added.toggled('/p/lib/a.dart', 3);
    expect(removed.isEmpty, isTrue);
    expect(removed.paths, isEmpty);
  });

  test('lists every breakpoint by file then line', () {
    final breakpoints = const Breakpoints()
        .toggled('/p/lib/b.dart', 9)
        .toggled('/p/lib/a.dart', 12)
        .toggled('/p/lib/a.dart', 2);

    expect(breakpoints.all, const [
      SourceLocation('/p/lib/a.dart', 2),
      SourceLocation('/p/lib/a.dart', 12),
      SourceLocation('/p/lib/b.dart', 9),
    ]);
  });

  test('removing one keeps the others of its file', () {
    final breakpoints = const Breakpoints()
        .toggled('/p/lib/a.dart', 2)
        .toggled('/p/lib/a.dart', 5)
        .without('/p/lib/a.dart', 2);

    expect(breakpoints.linesOf('/p/lib/a.dart'), {5});
  });

  test('reads back what it saved', () {
    final breakpoints = const Breakpoints()
        .toggled('/p/lib/a.dart', 5)
        .toggled('/p/lib/a.dart', 2);

    final json = breakpoints.toJson();
    expect(json, {
      '/p/lib/a.dart': [2, 5],
    });
    expect(Breakpoints.fromJson(json).all, breakpoints.all);
  });
}
