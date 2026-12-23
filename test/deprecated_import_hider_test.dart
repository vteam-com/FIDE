import 'package:fide/services/deprecated_import_hider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'resolved_code_helper.dart';
import 'test_files.dart';

/// A package whose `Strings` is deprecated, beside a name it alone gives.
const String _old = '''
@Deprecated('Use Strings from package:fresh/fresh.dart instead.')
class Strings {
  static const String hello = 'hello';
}

class Kept {}
''';

/// The package replacing `Strings`.
const String _fresh = '''
class Strings {
  static const String hello = 'hi';
}
''';

/// A file importing both, as `dart fix` leaves it, `Strings` ambiguous.
const String _main = '''
import 'package:fresh/fresh.dart';
import 'package:old/old.dart';

final Kept kept = Kept();
final String greeting = Strings.hello;
''';

void main() {
  late String project;

  setUp(() {
    project = tempPackage(
      'deprecated_import_hider_',
      packages: {'old': 'old', 'fresh': 'fresh'},
    );
    writeFile(p.join(project, 'old', 'lib', 'old.dart'), _old);
    writeFile(p.join(project, 'fresh', 'lib', 'fresh.dart'), _fresh);
  });

  test('hides the deprecated name from the import giving it', () async {
    final path = writeFile(p.join(project, 'lib', 'main.dart'), _main).path;

    final fixes = await resolvedCodeOf(project)
        .runResolved((units) => DeprecatedImportHider.fixesIn(units, [path]));

    expect(fixes, {
      path: _main.replaceFirst(
        "'package:old/old.dart';",
        "'package:old/old.dart' hide Strings;",
      ),
    });
  });

  test('adds the name to a hide the import has', () async {
    final path = writeFile(
      p.join(project, 'lib', 'main.dart'),
      _main.replaceFirst("old.dart';", "old.dart' hide Other;"),
    ).path;

    final fixes = await resolvedCodeOf(project)
        .runResolved((units) => DeprecatedImportHider.fixesIn(units, [path]));

    expect(
      fixes[path],
      contains("'package:old/old.dart' hide Other, Strings;"),
    );
  });

  test('leaves out a file with no ambiguous name', () async {
    final path = writeFile(
      p.join(project, 'lib', 'main.dart'),
      "import 'package:old/old.dart';\n\nfinal Kept kept = Kept();\n",
    ).path;

    final fixes = await resolvedCodeOf(project)
        .runResolved((units) => DeprecatedImportHider.fixesIn(units, [path]));

    expect(fixes, isEmpty);
  });
}
