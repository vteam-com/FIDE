import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/goto_line_dialog.dart';
import 'package:fide/models/debug_command.dart';
import 'package:fide/models/folder_view.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/active_terminal.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/breakpoints_notifier.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/panel_tab.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/app_quit.dart';
import 'package:fide/widget_services/app_command.dart';
import 'package:fide/widget_services/file_open_actions.dart';
import 'package:fide/widget_services/palette_commands.dart';
import 'package:fide/widget_services/project_git_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Builds the app's native menus; every item runs its command through
/// [ref], showing any dialog over [context].
class NativeMenuBuilder {
  /// Context under the app's navigator, for the dialogs menu items open.
  final BuildContext context;

  /// Reaches the state and commands the menu items act on.
  final WidgetRef ref;

  /// Creates the builder of the menus acting through [ref] and [context].
  NativeMenuBuilder({required this.context, required this.ref});

  /// Builds the native platform menu structure for the app shell.
  List<PlatformMenu> buildMenus() {
    return [
      _buildFideMenu(),
      _buildFileMenu(),
      _buildEditMenu(),
      _buildViewMenu(),
      _buildRunMenu(),
    ];
  }

  /// Shows the palette over the project's files and the commands these
  /// menus and the panels offer now, the commands alone unless [withFiles].
  Future<void> showPalette({bool withFiles = true}) => openPalette(
    context,
    ref,
    commands: paletteCommands(context, ref, menus: buildMenus()),
    withFiles: withFiles,
  );

  /// Builds the FIDE application menu (About, Settings, Quit).
  PlatformMenu _buildFideMenu() {
    return PlatformMenu(
      label: AppName.short,
      menus: [
        PlatformMenuItem(label: RunStrings.about, onSelected: _showAbout),
        PlatformMenuItem(
          label: AppStrings.settings,
          shortcut: AppShortcut.settings,
          onSelected: () => showSettings(ref.read),
        ),
        PlatformMenuItem(
          label: RunStrings.quitApp(AppName.short),
          shortcut: AppShortcut.quit,
          onSelected: quitApp,
        ),
      ],
    );
  }

  /// Shows the About dialog, naming FIDE's version.
  Future<void> _showAbout() async {
    final version = await ref.read(appVersionProvider.future);
    if (!context.mounted) return;
    showAboutDialog(
      context: context,
      applicationName: AppName.short,
      applicationVersion: version,
      applicationLegalese: RunStrings.copyrightOf(AppName.short),
    );
  }

  /// Builds the File menu: the palette, the [AppCommand]s, the Git items, then save and
  /// close.
  PlatformMenu _buildFileMenu() {
    final editor = ref.read(activeEditorProvider);
    return PlatformMenu(
      label: AppStrings.file,
      menus: [
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: RunStrings.goToFileCommand,
              shortcut: AppShortcut.quickOpen,
              onSelected: showPalette,
            ),
            PlatformMenuItem(
              label: RunStrings.runCommand,
              shortcut: AppShortcut.runCommand,
              onSelected: () => showPalette(withFiles: false),
            ),
          ],
        ),
        for (final group in AppCommand.groups)
          PlatformMenuItemGroup(
            members: [
              for (final command in group) command.menuItem(context, ref),
            ],
          ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: RunStrings.initializeRepository,
              onSelected: () => initProjectRepository(context, ref),
            ),
            PlatformMenuItem(
              label: AppStrings.refreshGitStatus,
              shortcut: AppShortcut.refreshGitStatus,
              onSelected: () => refreshProjectGitStatus(ref),
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: AppStrings.save,
              shortcut: AppShortcut.save,
              onSelected: editor.save,
            ),
            PlatformMenuItem(
              label: AppStrings.closeDocument,
              shortcut: AppShortcut.closeDocument,
              onSelected: editor.close,
            ),
          ],
        ),
      ],
    );
  }

  /// Builds the Edit menu with the find, go-to-line, go-to-definition, go
  /// back and forward, and clear terminal items.
  PlatformMenu _buildEditMenu() {
    final editor = ref.read(activeEditorProvider);
    final documents = ref.read(openDocumentsProvider.notifier);
    return PlatformMenu(
      label: RunStrings.edit,
      menus: [
        PlatformMenuItem(
          label: AppStrings.find,
          shortcut: AppShortcut.find,
          onSelected: editor.openSearch,
        ),
        PlatformMenuItem(
          label: AppStrings.formatFile,
          shortcut: AppShortcut.formatFile,
          onSelected: editor.formatFile,
        ),
        PlatformMenuItem(
          label: AppStrings.findNext,
          shortcut: AppShortcut.findNext,
          onSelected: editor.findNext,
        ),
        PlatformMenuItem(
          label: AppStrings.findPrevious,
          shortcut: AppShortcut.findPrevious,
          onSelected: editor.findPrevious,
        ),
        PlatformMenuItem(
          label: AppStrings.goToLine,
          shortcut: AppShortcut.goToLine,
          onSelected: () => GotoLineDialog.show(context, editor),
        ),
        PlatformMenuItem(
          label: AppStrings.goToDefinition,
          shortcut: AppShortcut.goToDefinition,
          onSelected: editor.goToDefinition,
        ),
        PlatformMenuItem(
          label: AppStrings.showActions,
          shortcut: AppShortcut.showActions,
          onSelected: editor.showActions,
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: AppStrings.goBack,
              shortcut: AppShortcut.goBack,
              onSelected: documents.goBack,
            ),
            PlatformMenuItem(
              label: AppStrings.goForward,
              shortcut: AppShortcut.goForward,
              onSelected: documents.goForward,
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: RunStrings.clearTerminal,
              shortcut: AppShortcut.clearTerminal,
              // Disabled, leaving ⌘K to the other panels, unless the
              // terminal is active
              onSelected: ref.read(terminalActiveProvider)
                  ? ref.read(activeTerminalProvider).clear
                  : null,
            ),
          ],
        ),
      ],
    );
  }

  /// Builds the Run menu: hot reload and hot restart the app of the
  /// platform shown, as the title bar's toolbar does, enabled while it
  /// runs; the debugger's commands, each enabled while it applies; and
  /// Toggle Breakpoint.
  PlatformMenu _buildRunMenu() {
    final debug = ref.read(shownDebuggerProvider);
    return PlatformMenu(
      label: RunStrings.run,
      menus: [
        PlatformMenuItemGroup(
          members: [
            for (final kind in HotReload.values)
              PlatformMenuItem(
                label: kind.label,
                shortcut: kind.shortcut,
                // The debugger shown when chosen, as for its commands
                onSelected: debug.runId == null
                    ? null
                    : () => shownDebugger(ref.read).hotReload(kind),
              ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            for (final command in DebugCommand.values)
              PlatformMenuItem(
                label: command.label,
                shortcut: command.shortcut,
                // The debugger shown when chosen, as the menus are rebuilt
                // only when its status changes, not when another platform
                // in the same status is shown
                onSelected: command.appliesTo(debug)
                    ? () => shownDebugger(ref.read).run(command)
                    : null,
              ),
          ],
        ),
        PlatformMenuItem(
          label: RunStrings.toggleBreakpoint,
          shortcut: AppShortcut.toggleBreakpoint,
          onSelected: () => toggleBreakpointAtCaret(ref.read),
        ),
      ],
    );
  }

  /// Builds the View menu with panel show/hide, panel-tab and zoom items.
  PlatformMenu _buildViewMenu() {
    final controller = ref.read(zoomProvider.notifier);
    return PlatformMenu(
      label: RunStrings.view,
      menus: [
        for (final panel in SidePanel.values)
          PlatformMenuItem(
            label: panel.commandLabel,
            shortcut: panel.shortcut,
            onSelected: () => togglePanelVisible(ref.read, panel),
          ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: RunStrings.nextLeftPanelTab,
              shortcut: AppShortcut.nextLeftPanelTab,
              onSelected: () => nextLeftPanelTab(ref.read),
            ),
            PlatformMenuItem(
              label: RunStrings.nextRightPanelTab,
              shortcut: AppShortcut.nextRightPanelTab,
              onSelected: () => nextRightPanelTab(ref.read),
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            for (final view in CenterView.values)
              PlatformMenuItem(
                label: view.label,
                onSelected: () => showCenterView(ref.read, view),
              ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: AppStrings.zoomIn,
              shortcut: AppShortcut.zoomIn,
              onSelected: controller.zoomIn,
            ),
            PlatformMenuItem(
              label: AppStrings.zoomOut,
              shortcut: AppShortcut.zoomOut,
              onSelected: controller.zoomOut,
            ),
            PlatformMenuItem(
              label: AppStrings.actualSize,
              shortcut: AppShortcut.actualSize,
              onSelected: controller.resetZoom,
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            for (final tab in LeftPanelTab.values)
              _tabItem(tab, () => switchLeftPanelTab(ref.read, tab)),
            PlatformMenuItem(
              label: FolderView.organized.label,
              shortcut: AppShortcut.organized,
              onSelected: () => showFolderView(ref.read, FolderView.organized),
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            for (final tab in RightPanelTab.values)
              _tabItem(tab, () => showRightPanelTab(ref.read, tab)),
          ],
        ),
      ],
    );
  }

  /// The View menu's item showing a side panel's [tab] through [onSelected].
  static PlatformMenuItem _tabItem(PanelTab tab, VoidCallback onSelected) =>
      PlatformMenuItem(
        label: tab.label,
        shortcut: tab.shortcut,
        onSelected: onSelected,
      );
}
