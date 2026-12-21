import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/location_row.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The project's breakpoints, by file then line, each marked as in the
/// editor's gutter, opening its line at a click, with its Remove button.
class DebugBreakpointList extends ConsumerWidget {
  /// Creates the list.
  const DebugBreakpointList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final breakpoints = ref.watch(breakpointsProvider);
    final root = ref.watch(currentProjectPathProvider) ?? '';
    final mark = StatusTone.error.readableIn(Theme.of(context).colorScheme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final location in breakpoints.all)
          LocationRow(
            // Where the file is; its name and line trail the row
            name: ProjectPaths(root).relativeOf(location.path),
            path: location.path,
            line: location.line,
            rootPath: root,
            icon: Icon(
              AppIcon.breakpoint,
              size: AppIconSize.small,
              color: mark,
            ),
            onTap: () => openLocation(ref.read, location),
            actions: [
              CompactIconButton(
                icon: AppIcon.remove,
                tooltip: RunStrings.removeBreakpoint,
                onPressed: () => ref
                    .read(breakpointsProvider.notifier)
                    .remove(location.path, location.line),
              ),
            ],
          ),
      ],
    );
  }
}
