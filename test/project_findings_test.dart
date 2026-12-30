import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/finding_kind.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/providers/project_findings.dart';
import 'package:fide/providers/project_rename.dart';
import 'package:fide/providers/saves_hold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'notifier_container.dart';
import 'open_project_helper.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_project_findings');
  late ProviderContainer container;

  setUp(() {
    writeFiles(project().path, {
      'pubspec.yaml': 'name: shop\nenvironment:\n  sdk: ^3.9.0\n',
      'lib/main.dart':
          "import 'cart.dart';\n\nvoid main() => print(Cart().total);\n",
      'lib/cart.dart':
          '/// The avaiable products.\n'
          'class Cart {\n'
          '  int get total => 0;\n'
          '}\n',
    });
    container = testContainer();
  });

  /// The texts of what the open project's analyses find of [kind].
  Future<List<String>> found(FindingKind kind) async => [
    for (final QualityIssue(:findings)
        in await container.read(projectFindingsProvider).of(kind))
      for (final finding in findings) finding.text,
  ];

  test('reads the words no dictionary knows', () async {
    openProjectAt(container, project().path);

    expect(await found(FindingKind.spelling), ['avaiable']);
  });

  test('tells what an edit left, though analyses are held back', () async {
    openProjectAt(container, project().path);
    expect(await found(FindingKind.spelling), ['avaiable']);

    // As the AI chat holds them while its task runs
    await whileSavesHeld(container.read, () async {
      final written = await correctSpellingInProject(
        container.read,
        'avaiable',
        'available',
      );
      expect(written.keys, [p.join(project().path, 'lib', 'cart.dart')]);
      expect(await found(FindingKind.spelling), isEmpty);
    });
    expect(
      File(p.join(project().path, 'lib', 'cart.dart')).readAsStringSync(),
      startsWith('/// The available products.'),
    );
  });

  test('says why it can\'t tell, never that nothing was found', () async {
    await expectLater(
      found(FindingKind.spelling),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          AppStrings.noProjectIsOpen,
        ),
      ),
    );

    openProjectAt(container, project().path);
    await expectLater(
      found(FindingKind.coverage),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          TestStrings.measureCoverageFirst,
        ),
      ),
    );
  });
}
