import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/recent_files_notifier.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the Info tab shows while nothing is selected: the files the open
/// project showed last in the editor, the most recent first, each opening
/// at a click, and Reopen All, opening them all; until a file was shown,
/// that selecting one fills the tab.
class RecentFilesView extends ConsumerWidget {
  /// Creates the view.
  const RecentFilesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paths = ref.watch(recentFilesProvider);
    if (paths.isEmpty) {
      return EmptyState(
        icon: RightPanelTab.info.icon,
        message: EditorStrings.noFileSelected,
      );
    }
    final rootPath = ref.watch(currentProjectPathProvider);
    return PanelScrollView(
      children: [
        SectionPanel(
          title: EditorStrings.recentFiles,
          icon: AppIcon.recent,
          count: paths.length,
          isExpanded: true,
          rightWidget: CompactTextButton(
            label: EditorStrings.reopenAll,
            onPressed: () => unawaited(reopenFiles(ref.read, paths)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final path in paths)
                TreeRow.filePath(
                  path,
                  rootPath: rootPath,
                  onTap: () => openFile(ref.read, path),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
