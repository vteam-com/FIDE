import 'package:fide/services/import_habits.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

void main() {
  final project = useTempDir('fide_import_habits_');

  /// The habits of a project whose files are [files] about Icon.
  ImportHabits habitsOf(Map<String, String> files) {
    writeFiles(project().path, {'pubspec.yaml': 'name: shop\n', ...files});
    return ImportHabits.readSync(project().path, {'Icon'});
  }

  /// The library [uri] names, imported with no prefix.
  ImportedLibrary library(String uri) => (library: uri, prefix: null);

  final material = library('package:material/material.dart');
  final widgets = library('package:widgets/widgets.dart');

  test('takes a name from where the files writing it do, whatever the '
      'others import', () {
    final habits = habitsOf({
      'lib/a.dart': "import '${widgets.library}';\n\nfinal a = Icon();\n",
      for (final file in ['b', 'c'])
        'lib/$file.dart': "import '${material.library}';\n",
    });
    expect(habits.usual([material, widgets], 'Icon'), widgets);
  });

  test('else from where most files import, telling nothing of a tie', () {
    final habits = habitsOf({
      'lib/a.dart': "import '${material.library}';\n",
      'lib/b.dart': '// Icon is only in a comment here\n',
    });
    expect(habits.usual([widgets, material], 'Icon'), material);
    expect(
      habits.usual([widgets, library('package:other/other.dart')], 'Icon'),
      isNull,
    );
  });

  test('a library is one however its imports write it, not its prefix', () {
    final own = p.join(project().path, 'lib/icons.dart');
    final habits = habitsOf({
      'lib/icons.dart': 'class Icon {}\n',
      'lib/a.dart': "import 'icons.dart';\n\nfinal a = Icon();\n",
      'lib/b.dart': "import 'package:shop/icons.dart';\n\nfinal b = Icon();\n",
      'lib/c.dart': "import '${widgets.library}';\n\nfinal c = Icon();\n",
    });
    expect(habits.usual([widgets, library(own)], 'Icon'), library(own));
    expect(
      habits.usual([widgets, (library: own, prefix: 'i')], 'Icon'),
      widgets,
    );
  });
}
