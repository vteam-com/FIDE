import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A [LocationRow] naming what is at [line] of the project file at
/// [path], shown with [icon], else the file's, and [note] in its tooltip,
/// that opens the file there when tapped, the review it is in staying in
/// view: a finding's place.
class FileLocationRow extends ConsumerWidget {
  /// Creates the row of [name], at [line] of [path]; named by its path
  /// relative to [rootPath] when [name] is null.
  const FileLocationRow({
    super.key,
    this.name,
    required this.path,
    required this.line,
    required this.rootPath,
    this.column = 1,
    this.actions = const [],
    this.icon,
    this.note,
  });

  /// Buttons acting on the place, at the row's end.
  final List<Widget> actions;

  /// 1-based column the caret goes to.
  final int column;

  /// The place's glyph, such as the kind of code it is in; the file's
  /// icon when null.
  final IconData? icon;

  /// 1-based line.
  final int line;

  /// What is there, such as a class name; the file's path relative to
  /// [rootPath] when null.
  final String? name;

  /// A line of the tooltip under the path, such as the kind of code the
  /// place is in; none when null.
  final String? note;

  /// Absolute path of the file.
  final String path;

  /// The project's root, the tooltip showing [path] relative to it.
  final String rootPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = this.icon;
    return LocationRow(
      icon: icon == null
          ? FileIconUtils.ofPath(path)
          : Icon(icon, size: AppIconSize.medium),
      name: name ?? ProjectPaths(rootPath).relativeOf(path),
      path: path,
      line: line,
      rootPath: rootPath,
      note: note,
      actions: actions,
      onTap: () => openFileAtLine(ref.read, path, line, column: column),
    );
  }
}
