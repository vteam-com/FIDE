import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/project_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromNode copies the node\'s type, date and size, with the Git '
      'status given', () {
    final modified = DateTime(2026, 1, 2);
    final node = ProjectNode(
      name: 'main.dart',
      path: '/p/lib/main.dart',
      type: ProjectNodeType.file,
      modified: modified,
      size: 42,
    );

    final item = FileSystemItem.fromNode(
      node,
      gitStatus: GitFileStatus.modified,
    );

    expect(item.name, 'main.dart');
    expect(item.path, '/p/lib/main.dart');
    expect(item.isDirectory, false);
    expect(item.modified, modified);
    expect(item.size, 42);
    expect(item.gitStatus, GitFileStatus.modified);
  });

  test('fromNode keeps a directory a directory', () {
    final node = ProjectNode(
      name: 'lib',
      path: '/p/lib',
      type: ProjectNodeType.directory,
    );

    expect(FileSystemItem.fromNode(node).isDirectory, true);
  });

  test('withGitStatus replaces the status alone', () {
    final item = FileSystemItem.fromPath('/p/a.dart', movedFrom: '/p/b.dart');

    final changed = item.withGitStatus(GitFileStatus.renamed);

    expect(changed.gitStatus, GitFileStatus.renamed);
    expect(changed.path, item.path);
    expect(changed.movedFrom, '/p/b.dart');
    expect(item.withGitStatus(GitFileStatus.clean), same(item));
  });

  test('fromPath builds a file or folder without reading the disk', () {
    final file = FileSystemItem.fromPath(
      '/p/new.txt',
      gitStatus: GitFileStatus.untracked,
    );
    expect(file.name, 'new.txt');
    expect(file.isDirectory, false);
    expect(file.size, isNull);
    expect(file.gitStatus, GitFileStatus.untracked);

    expect(
      FileSystemItem.fromPath('/p/gen/', isDirectory: true).isDirectory,
      true,
    );
  });

  test('isHidden marks dot files and folders, as the tree does', () {
    expect(FileSystemItem.fromPath('/p/.gitignore').isHidden, true);
    expect(
      FileSystemItem.fromPath('/p/.github', isDirectory: true).isHidden,
      true,
    );
    expect(FileSystemItem.fromPath('/p/lib/main.dart').isHidden, false);
  });
}
