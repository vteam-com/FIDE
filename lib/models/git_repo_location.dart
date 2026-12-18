import 'package:path/path.dart' as p;

/// Where a folder sits in its Git repository.
class GitRepoLocation {
  /// Creates the location of a folder [prefix] below the repository
  /// [root].
  const GitRepoLocation({required this.root, required this.prefix});

  /// Absolute path of the repository's top folder, as git prints it.
  final String root;

  /// The folder's path relative to [root] with a trailing slash, as
  /// `git rev-parse --show-prefix` prints it; empty for [root] itself.
  final String prefix;

  /// The repository path of the file named [fileName] in the folder.
  String pathOf(String fileName) => '$prefix$fileName';

  /// The repository's top folder as reached from the absolute [folder]
  /// this location describes: [folder] without the [prefix]'s folders,
  /// spelled as [folder] is, where [root] has its links resolved (macOS's
  /// `/tmp` is `/private/tmp`), so the files git lists under it match the
  /// project's own paths.
  String topAbove(String folder) {
    final depth = p.split(prefix).where((part) => part.isNotEmpty).length;
    var top = p.normalize(folder);
    for (var level = 0; level < depth; level++) {
      top = p.dirname(top);
    }
    return top;
  }
}
