import 'package:fide/services/dart_fixer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DartFixer.fixableCodesIn', () {
    test('reads the codes a dry run proposes fixes for', () {
      const report = '''
Computing fixes in demo (dry run)...

4 proposed fixes in 2 files.

lib/a.dart
  extraneous_modifier - 3 fixes

lib/b.dart
  unused_import - 1 fix

To fix an individual diagnostic, run one of:
  dart fix --apply --code=extraneous_modifier
''';

      expect(DartFixer.fixableCodesIn(report), {
        'extraneous_modifier',
        'unused_import',
      });
    });

    test('reads nothing when nothing is fixable', () {
      expect(DartFixer.fixableCodesIn('Nothing to fix!'), isEmpty);
    });
  });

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
        DartFixer.withoutSelfImports(
          fixed,
          path,
          packageRoot: project,
          packageName: 'demo',
        ),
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
          packageRoot: project,
          packageName: 'demo',
        ),
        'final P p = P();\n',
      );
    });

    test('keeps prefixed imports of other files', () {
      const other =
          "import 'package:demo/src/b.dart' as prefix0;\n"
          'final prefix0.Q q = prefix0.Q();\n';

      expect(
        DartFixer.withoutSelfImports(
          other,
          path,
          packageRoot: project,
          packageName: 'demo',
        ),
        other,
      );
    });

    test('drops the self-import of a file in a nested package', () {
      const nested = '$project/packages/core/lib/a.dart';
      expect(
        DartFixer.withoutSelfImports(
          "import 'package:core/a.dart' as prefix0;\n"
          'final prefix0.P p = P();\n',
          nested,
          packageRoot: '$project/packages/core',
          packageName: 'core',
        ),
        'final P p = P();\n',
      );
    });

    test("keeps another package's import at the same path", () {
      const other =
          "import 'package:other/src/a.dart' as prefix0;\n"
          'final prefix0.P p = prefix0.P();\n';

      expect(
        DartFixer.withoutSelfImports(
          other,
          path,
          packageRoot: project,
          packageName: 'demo',
        ),
        other,
      );
    });
  });
}
