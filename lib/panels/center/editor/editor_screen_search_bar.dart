import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/panels/center/editor/editor_search_controller.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/previous_next_buttons.dart';
import 'package:fide/widgets/search_replace_field.dart';
import 'package:fide/widgets/search_toggle_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Renders the inline editor search and replace controls and match
/// navigation actions.
class EditorScreenSearchBar extends StatelessWidget {
  /// Creates the find bar of [controller].
  const EditorScreenSearchBar({
    super.key,
    required this.controller,
    required this.onPreviousMatch,
    required this.onNextMatch,
    required this.onReplaceAll,
  });

  /// The query, options, matches and replacement shown.
  final EditorSearchController controller;

  /// Selects the next match.
  final VoidCallback onNextMatch;

  /// Selects the previous match.
  final VoidCallback onPreviousMatch;

  /// Replaces every match.
  final VoidCallback onReplaceAll;

  @override
  Widget build(BuildContext context) {
    return HeaderBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SearchReplaceField(
            searchField: AppTextField(
              controller: controller.queryController,
              focusNode: controller.queryFocusNode,
              hintText: EditorStrings.findInFile,
              icon: AppIcon.find,
              onChanged: controller.search,
              onSubmitted: (_ /* value */) => onNextMatch(),
            ),
            searchActions: [
              SearchToggleIcons(
                options: controller.options,
                onChanged: controller.setOptions,
              ),
              CompactIconButton(
                icon: AppIcon.close,
                onPressed: controller.close,
                tooltip: ShortcutHelpEntry.tooltip(
                  AppStrings.close,
                  AppShortcut.dismiss,
                ),
              ),
            ],
            replaceController: controller.replaceController,
            onReplace: controller.canReplace ? controller.replace : null,
            onReplaceAll: controller.canReplace ? onReplaceAll : null,
          ),
          const SizedBox(height: AppSpacing.tiny),
          Row(
            children: [
              const Spacer(),
              if (controller.matchCount > 0)
                PreviousNextButtons(
                  label: EditorStrings.positionOf(
                    controller.currentIndex + 1,
                    controller.matchCount,
                  ),
                  onPrevious: onPreviousMatch,
                  onNext: onNextMatch,
                  // As the Edit menu names them
                  previousTooltip: ShortcutHelpEntry.tooltip(
                    AppStrings.findPrevious,
                    AppShortcut.findPrevious,
                  ),
                  nextTooltip: ShortcutHelpEntry.tooltip(
                    AppStrings.findNext,
                    AppShortcut.findNext,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
