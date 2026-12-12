import 'dart:convert';
import 'dart:io';

import 'package:fide/services/package_inline_planner.dart';
import 'package:fide/services/package_usage_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The stub package's files, by path in its folder: its entry library
/// re-exports a file that imports it back, an import cycle of its own.
const Map<String, String> _package = {
  'pubspec.yaml': 'name: dots\nversion: 1.2.0\n',
  'LICENSE': 'MIT License\n\nPermission is hereby granted, free of charge\n',
  'lib/dots.dart': '''
library dots;

import 'src/painter.dart';
import 'src/unused.dart';

export 'src/options.dart';

class Dots {
  final Painter painter = Painter();
}
''',
  'lib/src/options.dart': '''
class DotOptions {}

class Unreached {}
''',
  'lib/src/painter.dart': '''
import 'package:dots/dots.dart';

class Painter {
  DotOptions? options;
}
''',
  'lib/src/unused.dart': 'class Unused {}\n',
};

/// A second stub package: its entry library holds only a part, named by
/// its library name, and a barrel re-exporting a barrel.
const Map<String, String> _kit = {
  'pubspec.yaml': 'name: kit\nversion: 0.1.0\n',
  'LICENSE': 'MIT License\n\nPermission is hereby granted, free of charge\n',
  'lib/kit.dart': '''
library kit;

export 'src/widgets.dart';

part 'src/impl.dart';
''',
  'lib/src/impl.dart': '''
part of kit;

class Impl {}
''',
  'lib/src/widgets.dart': "export 'button.dart';\n",
  'lib/src/button.dart': 'class Button {}\n',
  'lib/api.dart': '''
import 'kit.dart';

class Api {
  final Impl impl = Impl();
  final Button button = Button();
}
''',
};

/// Writes [content] at [path], making its folders.
void _write(String path, String content) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(content);

void main() {
  late Directory root;
  late String project;

  /// What the project at [project] uses of the stub package.
  PackageUsageAnalyzer analyzer() => const PackageUsageAnalyzer();

  setUp(() {
    root = Directory.systemTemp.createTempSync('fide_package_inline_');
    project = p.join(root.path, 'app');
    _write(
      p.join(project, 'pubspec.yaml'),
      'name: app\ndependencies:\n  dots: ^1.2.0\n',
    );
    _write(p.join(project, 'lib', 'main.dart'), '''
import 'package:dots/dots.dart';

final Dots dots = Dots();
final DotOptions options = DotOptions();
''');
    for (final MapEntry(key: path, value: content) in _package.entries) {
      _write(p.join(root.path, 'dots', path), content);
    }
    for (final MapEntry(key: path, value: content) in _kit.entries) {
      _write(p.join(root.path, 'kit', path), content);
    }
    _write(
      p.join(project, '.dart_tool', 'package_config.json'),
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {'name': 'dots', 'rootUri': '../../dots'},
          {'name': 'kit', 'rootUri': '../../kit'},
        ],
      }),
    );
  });

  tearDown(() => root.deleteSync(recursive: true));

  group('PackageInlinePlanner', () {
    test('copies the code reached, its own import cycle broken', () {
      final usage = analyzer().analyze(project, 'dots')!;
      final plan = const PackageInlinePlanner().plan(project, usage);
      final folder = p.join(project, 'lib', 'third_party', 'dots');
      String copy(String path) => plan.copies[p.join(folder, path)]!;

      expect(plan.folder, folder);
      expect(plan.copies.keys.map((path) => p.relative(path, from: folder)), {
        'dots.dart',
        p.join('src', 'options.dart'),
        p.join('src', 'painter.dart'),
      });
      expect(
        copy('dots.dart'),
        startsWith('// Inlined from dots 1.2.0, under the license in LICENSE'),
      );
      expect(copy('dots.dart'), isNot(contains('library dots;')));
      expect(copy('dots.dart'), isNot(contains('unused.dart')));
      expect(copy(p.join('src', 'options.dart')), isNot(contains('Unreached')));
      expect(
        copy(p.join('src', 'painter.dart')),
        contains("import 'options.dart';"),
      );
      expect(copy(p.join('src', 'painter.dart')), isNot(contains('dots.dart')));
      expect(
        plan.edited[p.join(project, 'lib', 'main.dart')],
        startsWith("import 'package:app/third_party/dots/dots.dart';"),
      );
      expect(plan.license.key, p.join(folder, 'LICENSE'));
    });

    test('copies the library of a part and the barrels between', () {
      _write(
        p.join(project, 'pubspec.yaml'),
        'name: app\ndependencies:\n  kit: ^0.1.0\n',
      );
      _write(p.join(project, 'lib', 'main.dart'), '''
import 'package:kit/api.dart';

final Api api = Api();
''');
      _write(p.join(project, 'test', 'main_test.dart'), '''
import 'package:kit/api.dart';

final Api api = Api();
''');
      final usage = analyzer().analyze(project, 'kit')!;
      final plan = const PackageInlinePlanner().plan(project, usage);
      final folder = p.join(project, 'lib', 'third_party', 'kit');
      String copy(String path) => plan.copies[p.join(folder, path)]!;

      expect(plan.copies.keys.map((path) => p.relative(path, from: folder)), {
        'kit.dart',
        'api.dart',
        p.join('src', 'impl.dart'),
        p.join('src', 'widgets.dart'),
        p.join('src', 'button.dart'),
      });
      expect(copy('kit.dart'), contains("part 'src/impl.dart';"));
      expect(copy('kit.dart'), contains("export 'src/widgets.dart';"));
      expect(
        copy(p.join('src', 'impl.dart')),
        contains("part of '../kit.dart';"),
      );
      expect(
        copy(p.join('src', 'widgets.dart')),
        contains("export 'button.dart';"),
      );
      expect(
        plan.edited[p.join(project, 'test', 'main_test.dart')],
        startsWith("import 'package:app/third_party/kit/api.dart';"),
      );
    });

    test('refuses what the copy could not stand in for', () {
      final usage = analyzer().analyze(project, 'dots')!;
      String? blocker() =>
          const PackageInlinePlanner().blockerOf(project, usage);

      expect(blocker(), isNull);
      _write(p.join(root.path, 'dots', 'LICENSE'), 'All rights reserved.\n');
      expect(blocker(), 'its license is not MIT, BSD or Apache');
      _write(
        p.join(root.path, 'dots', 'pubspec.yaml'),
        'name: dots\nflutter:\n  plugin: {}\n',
      );
      expect(blocker(), 'it is a plugin, with native code');
      _write(
        p.join(project, 'pubspec.yaml'),
        'name: app\ndev_dependencies:\n  dots: ^1.2.0\n',
      );
      expect(blocker(), 'it is not a dependency of the app');
      expect(
        () => const PackageInlinePlanner().plan(project, usage),
        throwsA(isA<PackageInlineException>()),
      );
    });
  });
}
