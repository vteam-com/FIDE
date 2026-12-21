
import 'package:fide/services/file_entry_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_files.dart';

void main() {
  final root = useTempDir('fide_entries_');
  const files = FileEntryService();

  test('creates, renames and deletes files and folders', () async {
    final folder = '${root().path}/a/b';
    final file = '$folder/x.dart';

    await files.create(folder, isDirectory: true);
    await files.create(file, isDirectory: false);
    expect(files.exists(file), true);
    expect(files.folderExists(folder), true);
    expect(files.folderExists(file), false);

    await files.rename(file, '$folder/y.dart', isDirectory: false);
    expect(files.exists(file), false);
    expect(files.exists('$folder/y.dart'), true);

    await files.delete('${root().path}/a', isDirectory: true);
    expect(files.exists(folder), false);
    expect(files.folderExists(folder), false);
  });
}
