import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/widget_services/selected_file_builder.dart';
import 'package:fide/widgets/diff_counter.dart';
import 'package:fide/widgets/filename_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// A file a change touches, as the Git panel lists it, in the working
/// copy's changes and in a commit's alike: its path relative to the
/// repository, colored by how it changed, where it moved from, its +/- line
/// counts, and the [actions] acting on it.
class GitFileRow extends StatelessWidget {
  /// Creates the row of the file at [path], in the repository whose top
  /// folder is [repoRoot].
  const GitFileRow({
    super.key,
    required this.repoRoot,
    required this.path,
    required this.status,
    this.movedFrom,
    this.stats,
    this.onTap,
    this.actions = const [],
  });

  /// Buttons acting on the file, at the row's end, such as Stage.
  final List<Widget> actions;

  /// The repository path the file moved from; null when it didn't move.
  final String? movedFrom;

  /// Called with the file's item when the row is tapped; the row isn't
  /// tappable when null.
  final ValueChanged<FileSystemItem>? onTap;

  /// The file's path in the repository, as Git prints it; a folder's ends
  /// with `/`, as porcelain lists a wholly untracked one.
  final String path;

  /// The repository's top folder, where [path] starts.
  final String repoRoot;

  /// Lines added and removed; no counter when null.
  final GitDiffStats? stats;

  /// How the file changed.
  final GitFileStatus status;

  @override
  Widget build(BuildContext context) {
    final origin = movedFrom;
    final item = FileSystemItem.fromPath(
      p.join(repoRoot, path),
      isDirectory: path.endsWith('/'),
      gitStatus: status,
      movedFrom: origin == null ? null : p.join(repoRoot, origin),
    );
    final onTap = this.onTap;
    // Selecting a file rebuilds its row and the one it leaves, not the
    // whole list
    return SelectedFileBuilder(
      path: item.path,
      builder: (_, isSelected) => FileNameWidget(
        fileItem: item,
        isSelected: isSelected,
        showGitBadge: false,
        showPath: true,
        rootPath: repoRoot,
        trailing: DiffCounter(gitStats: stats),
        onTap: onTap == null ? null : () => onTap(item),
        actions: actions,
      ),
    );
  }
}
