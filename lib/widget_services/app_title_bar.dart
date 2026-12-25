import 'dart:io';
import 'dart:math';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/app_view_state.dart';
import 'package:fide/models/recent_project_facts.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/app_view_notifier.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/app_command.dart';
import 'package:fide/widget_services/debug_target.dart';
import 'package:fide/widget_services/debug_toolbar.dart';
import 'package:fide/widget_services/project_icon.dart';
import 'package:fide/widget_services/quality_score_button.dart';
import 'package:fide/widget_services/recent_project_icon.dart';
import 'package:fide/widget_services/update_button.dart';
import 'package:fide/widgets/app_menu_bar.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/dropdown_menu_button.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/leading_center_row.dart';
import 'package:fide/widgets/priority_row.dart';
import 'package:fide/widgets/project_version_label.dart';
import 'package:fide/widgets/recent_project_label.dart';
import 'package:fide/widgets/truncated_text.dart';
import 'package:fide/widgets/window_buttons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

// Widgets

/// The window's title bar: the project menu, naming the project and its
/// version ([ProjectVersionLabel]), telling apart two windows on copies of
/// one project, each recent project listed with its version and last
/// change ([RecentProjectLabel]), and its
/// quality score ([QualityScoreButton]) beside it, the app menus where the
/// platform has no native menu bar, the [DebugToolbar] midway between
/// them and the side panel buttons, followed by what it targets
/// ([DebugTarget]) while the project's name keeps its width beside it,
/// the side panel buttons showing while a project
/// is open, the update button while a newer FIDE is out, the settings button, and the
/// window buttons on Linux. While the settings screen shows, it holds only
/// the button closing it.
class AppTitleBar extends ConsumerStatefulWidget {
  /// Creates the title bar showing [menus] off macOS.
  const AppTitleBar({super.key, required this.menus});

  /// The app menus; macOS shows them natively, other platforms in this bar.
  final List<PlatformMenuItem> menus;

  @override
  ConsumerState<AppTitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends ConsumerState<AppTitleBar> {
  @override
  Widget build(BuildContext context) {
    // The native window buttons do not zoom: keep their space on screen and
    // the bar no shorter than they need
    final zoom = ref.watch(zoomProvider);
    return SizedBox(
      height: AppSize.titleBarHeight / min(zoom, AppZoom.actualSize),
      child: Row(
        children: [
          // Drags the window, runs the platform's title-bar double-click
          // action and opens the system window menu on a secondary click.
          Expanded(child: DragToMoveArea(child: _buildBar())),
          // The hidden title bar drops Linux's native window buttons
          if (Platform.isLinux) const WindowButtons(),
        ],
      ),
    );
  }

  /// The bar's content, dragging the window from its empty space.
  Widget _buildBar() {
    final zoom = ref.watch(zoomProvider);
    final settingsVisible = ref.watch(settingsVisibleProvider);
    final showsWorkspace =
        !settingsVisible &&
        ref.watch(appViewProvider) == AppViewState.mainLayout;
    return Container(
      // Transparent so the window's workspace gradient runs behind it
      color: Colors.transparent,
      padding: AppPadding.titleBar,
      // The two sides share the width left by the panel buttons equally,
      // so those buttons sit at the bar's center whatever the sides hold
      child: Row(
        children: [
          Expanded(
            child: settingsVisible
                ? const SizedBox.shrink()
                // The title gives way first as the bar narrows
                : LeadingCenterRow(
                    spacing: AppSpacing.large,
                    leading: _buildTitleAndMenus(zoom),
                    center: showsWorkspace
                        ? const DebugToolbar()
                        : const SizedBox.shrink(),
                    // What the toolbar targets hides before the title
                    // narrows
                    extra: showsWorkspace ? const DebugTarget() : null,
                  ),
          ),
          if (showsWorkspace) _buildPanelToggleButtons(),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!settingsVisible) const UpdateButton(),
                settingsVisible
                    ? _buildCloseSettingsButton()
                    : _buildSettingsButton(),
                // Space for the native window controls on Windows
                if (Platform.isWindows)
                  const SizedBox(width: AppSize.desktopWindowControlsSpacing),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The project title, then the app menus off macOS, which shows them
  /// natively; as the bar narrows, those menus fold into one menu button
  /// rather than squeezing the title. [zoom] scales the space kept for the
  /// macOS traffic lights.
  Widget _buildTitleAndMenus(double zoom) {
    final menusInBar = !Platform.isMacOS;
    return PriorityRow(
      packed: true,
      leading: Platform.isMacOS
          ? SizedBox(width: AppSize.macWindowControlsSpacing / zoom)
          : null,
      title: _buildProjectTitle(),
      trailing: menusInBar ? AppMenuBar(menus: widget.menus) : null,
      compactTrailing: menusInBar
          ? AppMenuBar.compact(menus: widget.menus)
          : null,
    );
  }

  /// The project dropdown, or the app title while no project is open.
  Widget _buildProjectTitle() {
    return Consumer(
      builder: (_, ref, _) {
        final currentProjectPath = ref.watch(currentProjectPathProvider);
        final mruFolders = ref.watch(mruFoldersProvider);
        // Look up the recent projects' icons and versions ahead of the menu.
        for (final folder in ref.watch(accessibleMruFoldersProvider)) {
          ref
            ..read(projectIconPathProvider(folder))
            ..read(recentProjectFactsProvider(folder));
        }
        if (currentProjectPath == null) return _buildAppTitle();
        return Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tiny,
          children: [
            Flexible(
              child: _buildProjectDropdown(currentProjectPath, mruFolders, ref),
            ),
            const QualityScoreButton(),
          ],
        );
      },
    );
  }

  /// The project dropdown button, naming the open project and its version,
  /// opening the recent projects and the project commands.
  Widget _buildProjectDropdown(
    String currentProjectPath,
    List<String> mruFolders,
    WidgetRef ref,
  ) {
    return DropdownMenuButton<VoidCallback>(
      itemBuilder: (_ /*context*/) => _buildDropdownMenuItems(
        mruFolders,
        ref.read(accessibleMruFoldersProvider),
      ),
      onSelected: (action) => action(),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.medium,
        children: [
          ProjectIcon(projectPath: currentProjectPath),
          Flexible(
            child: TruncatedText(
              p.basename(currentProjectPath),
              style: AppTextStyle.body,
            ),
          ),
          ?_buildVersion(
            ref.watch(
              projectMetricsProvider.select((metrics) => metrics.versionLabel),
            ),
          ),
        ],
      ),
    );
  }

  /// The [ProjectVersionLabel] of [label]; null when there is none.
  Widget? _buildVersion(String? label) => label == null
      ? null
      : ProjectVersionLabel(label, key: const Key('keyProjectVersion'));

  /// Builds the centred app title text widget.
  Widget _buildAppTitle() {
    return TruncatedText(AppStrings.appTagline, style: AppTextStyle.body);
  }

  /// The buttons showing or hiding each [SidePanel], an ⌥-click showing it
  /// large, each highlighted while its panel shows.
  Widget _buildPanelToggleButtons() {
    return Padding(
      padding: AppPadding.titleBar,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.medium,
        children: [
          for (final panel in SidePanel.values)
            CompactIconButton.svg(
              key: panel.toggleKey,
              svgAsset: panel.asset,
              selected: ref.watch(panel.visibleProvider),
              onPressed: () => togglePanelVisible(
                ref.read,
                panel,
                large: HardwareKeyboard.instance.isAltPressed,
              ),
              tooltip: panel.tooltip,
            ),
        ],
      ),
    );
  }

  /// Builds the settings gear icon button in the title bar.
  Widget _buildSettingsButton() {
    return CompactIconButton(
      icon: Icons.settings,
      onPressed: () => showSettings(ref.read),
      tooltip: ShortcutHelpEntry.tooltip(
        AppStrings.settings,
        AppShortcut.settings,
      ),
    );
  }

  /// The button leaving the settings screen, as Escape does.
  Widget _buildCloseSettingsButton() {
    return CompactIconButton.close(
      onPressed: () => showSettings(ref.read, visible: false),
      tooltip: ShortcutHelpEntry.tooltip(AppStrings.close, AppShortcut.dismiss),
    );
  }

  /// The project menu: recent projects ([accessible] ones openable), then
  /// the [AppCommand.projectMenuGroups]; each entry's value runs it.
  List<PopupMenuEntry<VoidCallback>> _buildDropdownMenuItems(
    List<String> mruFolders,
    Set<String> accessible,
  ) {
    return [
      for (final folderPath in mruFolders)
        _buildRecentProjectItem(folderPath, accessible.contains(folderPath)),
      for (final (index, group) in AppCommand.projectMenuGroups.indexed) ...[
        if (mruFolders.isNotEmpty || index > 0) const PopupMenuDivider(),
        for (final command in group) command.popupItem(context, ref),
      ],
    ];
  }

  /// The menu entry switching to [folderPath], its version and last change
  /// under its name ([RecentProjectLabel]; the open project's version as
  /// the title shows it, edits included), disabled and in the error color
  /// when not [hasAccess], as the welcome screen's list shows it.
  PopupMenuItem<VoidCallback> _buildRecentProjectItem(
    String folderPath,
    bool hasAccess,
  ) {
    final facts =
        ref.read(recentProjectFactsProvider(folderPath)).value ??
        RecentProjectFacts.unknown;
    final name = p.basename(folderPath);
    return IconMenuItem(
      value: () => ref.read(appViewProvider.notifier).loadProject(folderPath),
      icon: null,
      leading: RecentProjectIcon(projectPath: folderPath, hasAccess: hasAccess),
      label: name,
      labelWidget: RecentProjectLabel(
        name: name,
        facts:
            (folderPath == ref.read(currentProjectPathProvider)
                    ? facts.withVersion(
                        ref.read(projectMetricsProvider).versionLabel,
                      )
                    : facts)
                .summary(),
      ),
      enabled: hasAccess,
      isError: !hasAccess,
    );
  }
}
