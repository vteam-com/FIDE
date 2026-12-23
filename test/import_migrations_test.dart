import 'package:fide/models/import_migrations.dart';
import 'package:flutter_test/flutter_test.dart';

/// The library Flutter deprecated.
const String _old = 'package:flutter/material.dart';

/// The library replacing it.
const String _new = 'package:material_ui/material_ui.dart';

void main() {
  group('ImportMigrations.learnedFrom', () {
    test('learns the URI a file swapped for one other', () {
      final migrations = ImportMigrations.learnedFrom(
        {'a.dart': "import 'x.dart';\nimport '$_old';\n"},
        {'a.dart': "import 'x.dart';\nimport '$_new';\n"},
        deprecatedLines: {
          'a.dart': {2},
        },
      );

      expect(migrations.targets, {_old: _new});
    });

    test('ignores a library dart fix swapped that was not deprecated', () {
      final migrations = ImportMigrations.learnedFrom(
        {'a.dart': "import '$_old';\nimport 'localizations.dart';\n"},
        {'a.dart': "import '$_old';\nimport '$_new';\n"},
        deprecatedLines: {
          'a.dart': {1},
        },
      );

      expect(migrations.isEmpty, isTrue);
    });

    test('ignores a file adding more than one import', () {
      final migrations = ImportMigrations.learnedFrom(
        {'main.dart': "import '$_old';\n"},
        {
          'main.dart':
              "import 'package:cupertino_ui/cupertino_ui.dart';\n"
              "import '$_new';\n",
        },
        deprecatedLines: {
          'main.dart': {1},
        },
      );

      expect(migrations.isEmpty, isTrue);
    });

    test('moves each library where most files moved it, none on a tie', () {
      final migrations = ImportMigrations.learnedFrom(
        {
          'a.dart': "import '$_old';\n",
          'b.dart': "import '$_old';\n",
          'c.dart': "import '$_old';\n",
          'd.dart': "import 'one.dart';\n",
          'e.dart': "import 'one.dart';\n",
        },
        {
          'a.dart': "import '$_new';\n",
          'b.dart': "import '$_new';\n",
          'c.dart': "import 'other.dart';\n",
          'd.dart': "import 'two.dart';\n",
          'e.dart': "import 'three.dart';\n",
        },
        deprecatedLines: {
          for (final file in ['a', 'b', 'c', 'd', 'e']) '$file.dart': {1},
        },
      );

      expect(migrations.targets, {_old: _new});
    });
  });

  group('ImportMigrations.applyTo', () {
    const migrations = ImportMigrations({_old: _new});

    test('moves imports and exports, keeping prefix, hide and quotes', () {
      const content =
          '// ignore_for_file: deprecated_member_use\n'
          "import '$_old' as m hide Colors;\n"
          'export "$_old";\n'
          "import 'other.dart';\n";

      expect(
        migrations.applyTo(content),
        '// ignore_for_file: deprecated_member_use\n'
        "import '$_new' as m hide Colors;\n"
        'export "$_new";\n'
        "import 'other.dart';\n",
      );
    });

    test('leaves a file importing no moved library as it is', () {
      const content = "import 'other.dart';\n";

      expect(migrations.applyTo(content), same(content));
    });
  });
}
