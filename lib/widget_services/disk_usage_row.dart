import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/percent_of.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A row of the Packages tab's Disk Usage: a folder, or files summed, its
/// size, then its share of [wholeBytes] and its other [facts], dimmed;
/// a folder's menu reveals it in the file manager and copies its path.
class DiskUsageRow extends ConsumerWidget {
  /// Creates the row [name] of [bytes].
  const DiskUsageRow({
    super.key,
    required this.name,
    required this.bytes,
    this.path,
    this.wholeBytes,
    this.facts = const [],
    this.note,
    this.depth = 0,
    this.actions = const [],
  });

  /// What the row measures, such as a folder's name.
  final String name;

  /// The bytes it takes.
  final int bytes;

  /// The folder measured, as an absolute path: its tooltip and menu; null
  /// for files summed, which have neither.
  final String? path;

  /// The bytes of the whole the row is part of, telling its share; none
  /// when null.
  final int? wholeBytes;

  /// More facts after its size and share, such as what can be freed.
  final List<String> facts;

  /// What it is, in its tooltip, such as why it can go.
  final String? note;

  /// Nesting level, such as the SDK bundled in another.
  final int depth;

  /// Buttons acting on it, such as Clean.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = this.path;
    final whole = wholeBytes;
    return TreeRow(
      icon: Icon(
        path == null ? Icons.insert_drive_file_outlined : Icons.folder,
      ),
      name: name,
      path: path,
      note: note,
      depth: depth,
      trailing: [
        Text(
          [
            bytes.readableSize,
            if (whole != null) '${percentOf(bytes, whole)}%',
            ...facts,
          ].join(AppStrings.factSeparator),
          style: AppTextStyle.secondary(context),
        ),
      ],
      actions: actions,
      showMenuButton: path != null,
      onContextMenu: path == null
          ? null
          : (position) => showActionMenu(
              context,
              position,
              FileAction.onDiskMenu(
                context,
                ref,
                path,
                projectPath: ref.read(currentProjectPathProvider),
              ),
            ),
    );
  }
}
