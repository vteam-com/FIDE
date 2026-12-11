import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory project;
  late ProviderContainer container;
  late LastOpenedFileNotifier notifier;

  /// The file selected in the editor, if any.
  FileSystemItem? selected() => container.read(selectedFileProvider);

  /// Creates [name] in the project and returns its path.
  String file(String name) {
    final path = p.join(project.path, name);
    File(path).writeAsStringSync('void main() {}');
    return path;
  }

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_last_file_');
    SharedPreferences.setMockInitialValues({});
    container = prefsContainer();
    notifier = container.read(lastOpenedFileProvider.notifier);
  });

  tearDown(() => project.deleteSync(recursive: true));

  test('save remembers the file and tryReopen selects it', () async {
    final path = file('main.dart');

    await notifier.save(path);
    await notifier.tryReopen(project.path);

    expect(container.read(lastOpenedFileProvider), path);
    expect(selected()?.path, path);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.lastOpenedFile), path);
  });

  test('skips a file outside the project, missing or unsupported', () async {
    final elsewhere = Directory.systemTemp.createTempSync('fide_other_');
    addTearDown(() => elsewhere.deleteSync(recursive: true));
    final outside = p.join(elsewhere.path, 'main.dart');
    File(outside).writeAsStringSync('');

    for (final path in [outside, p.join(project.path, 'gone.dart')]) {
      SharedPreferences.setMockInitialValues({PrefKeys.lastOpenedFile: path});
      await notifier.tryReopen(project.path);
    }
    SharedPreferences.setMockInitialValues({
      PrefKeys.lastOpenedFile: file('app.bin'),
    });
    await notifier.tryReopen(project.path);

    expect(selected(), isNull);
  });

  test('the provider selects the reopened file', () async {
    final path = file('main.dart');
    SharedPreferences.setMockInitialValues({PrefKeys.lastOpenedFile: path});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container
        .read(lastOpenedFileProvider.notifier)
        .tryReopen(project.path);

    expect(container.read(selectedFileProvider)?.path, path);
  });
}
