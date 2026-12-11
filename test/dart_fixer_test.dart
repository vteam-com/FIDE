import 'package:fide/services/dart_fixer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DartFixer.withoutSelfImports', () {
    const project = '/demo';
    const path = '$project/lib/src/a.dart';

    test('drops the import of the file itself and its prefix', () {
      const fixed = '''
import 'package:demo/src/a.dart' as prefix0;

import 'b.dart';

class P {}

final prefix0.P p = P();
final Q q = Q();
''';

      expect(
        DartFixer.withoutSelfImports(fixed, path, projectPath: project),
        '''

import 'b.dart';

class P {}

final P p = P();
final Q q = Q();
''',
      );
    });

    test('drops a relative import of the file itself', () {
      expect(
        DartFixer.withoutSelfImports(
          "import 'a.dart' as prefix1;\nfinal prefix1.P p = P();\n",
          path,
          projectPath: project,
        ),
        'final P p = P();\n',
      );
    });

    test('keeps prefixed imports of other files', () {
      const other =
          "import 'package:demo/src/b.dart' as prefix0;\n"
          'final prefix0.Q q = prefix0.Q();\n';

      expect(
        DartFixer.withoutSelfImports(other, path, projectPath: project),
        other,
      );
    });
  });
}
