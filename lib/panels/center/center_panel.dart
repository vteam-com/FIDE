import 'package:fide/constants/constants.dart';
import 'package:fide/panels/center/accessibility_panel.dart';
import 'package:fide/panels/center/app_icons_panel.dart';
import 'package:fide/panels/center/architecture/architecture_panel.dart';
import 'package:fide/panels/center/bottom_panel.dart';
import 'package:fide/panels/center/editor/editor_screen.dart';
import 'package:fide/panels/center/package_dependencies_panel.dart';
import 'package:fide/panels/center/project_overview_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/dart_language_server_provider.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/panel_island.dart';
import 'package:fide/widget_services/project_scoped.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/panel_surface.dart';
import 'package:fide/widgets/resizable_splitter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The center panel host widget: a center view (Project Overview, App
/// Icons, Architecture), else the active editor, else the project
/// overview; the bottom panel below, while shown: the terminal, or the
/// output of the app's builds and runs ([BottomPanel]).
class CenterPanel extends ConsumerStatefulWidget {
  /// Closes the active editor tab.
  final VoidCallback? onClose;

  /// Creates the center panel.
  const CenterPanel({super.key, this.onClose});

  @override
  ConsumerState<CenterPanel> createState() => _CenterPanelState();
}

class _CenterPanelState extends ConsumerState<CenterPanel> {
  double _terminalHeight = AppSize.terminalDefaultHeight;

  /// Tallest the terminal may be in the last layout, leaving the editor
  /// [AppSize.editorMinHeight].
  double _maxTerminalHeight = AppSize.bottomPanelMaxHeight;

  /// The main content, built once per [CenterPanel.onClose], so resizing
  /// the terminal or the side panels hands it the same widget and the
  /// editor under it doesn't rebuild.
  late Widget _content = _CenterContent(onClose: widget.onClose);

  @override
  void didUpdateWidget(covariant CenterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onClose != oldWidget.onClose) {
      _content = _CenterContent(onClose: widget.onClose);
    }
  }

  /// Resizes the terminal by its splitter's [delta]; an expanded terminal
  /// stops being expanded and resizes from its expanded height.
  void _onTerminalResize(double delta) {
    final expanded = bottomPanelExpandedProvider;
    if (ref.read(expanded)) {
      ref.read(expanded.notifier).set(false);
      _terminalHeight = _maxTerminalHeight;
    }
    setState(() {
      _terminalHeight = (_terminalHeight - delta).clamp(
        AppSize.terminalMinHeight,
        _maxTerminalHeight,
      );
    });
  }

  /// The terminal's height in a center panel [availableHeight] tall: the
  /// dragged height, or the tallest when [expanded], shrunk so the editor
  /// keeps [AppSize.editorMinHeight].
  double _fitTerminalHeight(double availableHeight, {required bool expanded}) {
    _maxTerminalHeight = (availableHeight - AppSize.editorMinHeight).clamp(
      AppSize.terminalMinHeight,
      AppSize.bottomPanelMaxHeight,
    );
    if (expanded) return _maxTerminalHeight;
    return _terminalHeight.clamp(AppSize.terminalMinHeight, _maxTerminalHeight);
  }

  @override
  Widget build(BuildContext context) {
    final terminalVisible = ref.watch(bottomPanelVisibleProvider);
    final terminalExpanded = ref.watch(bottomPanelExpandedProvider);
    return LayoutBuilder(
      builder: (_ /*context*/, constraints) => Column(
        children: [
          // Main content takes remaining space
          Expanded(child: _content),
          // Terminal section (always shown if visible, independent of editor state)
          if (terminalVisible) ...[
            // Resizable splitter
            ResizableSplitter(onResize: _onTerminalResize, isHorizontal: true),

            // Terminal at bottom
            SizedBox(
              height: _fitTerminalHeight(
                constraints.maxHeight,
                expanded: terminalExpanded,
              ),
              child: const PanelIsland(
                panel: SidePanel.bottom,
                child: BottomPanel(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The center panel's main content on its island: the center view shown,
/// else the active file's editor, else the project overview. Apart from
/// the terminal, so resizing it rebuilds nothing here.
class _CenterContent extends ConsumerWidget {
  /// Creates the content; [onClose] closes the active editor tab.
  const _CenterContent({this.onClose});

  /// Closes the active editor tab.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only the active file's path: its text and caret change on each edit
    final activeFile = ref.watch(activeFilePathProvider);
    ref.listen(activeFilePathProvider, (previous, next) {
      final view = ref.read(centerViewProvider.notifier);
      final opened = ref.read(centerViewOpenedFileProvider.notifier);
      final after = centerViewAfterFileChange(
        previous: previous,
        next: next,
        showing: ref.read(centerViewProvider),
        opened: ref.read(centerViewOpenedFileProvider),
      );
      opened.set(after.opened);
      view.set(after.view);
    });

    // Determine the main content to display
    final Widget mainContent = switch (ref.watch(centerViewProvider)) {
      CenterView.overview => const ProjectOverviewPanel(),
      CenterView.appIcons => ProjectScoped(
        (path) => AppIconsPanel(projectPath: path),
      ),
      CenterView.architecture => const ArchitecturePanel(),
      CenterView.packageDependencies => const PackageDependenciesPanel(),
      CenterView.accessibility => ProjectScoped(
        (path) => AccessibilityPanel(projectPath: path),
      ),
      null when activeFile != null => _editorOf(ref, activeFile),
      null => const ProjectOverviewPanel(),
    };

    // The overview sits on the side panels' surface, as one of them
    final isOverview = mainContent is ProjectOverviewPanel;
    return PanelIsland(
      isClear: isOverview,
      isOutlinedBySurfaces: isOverview,
      child: isOverview ? PanelSurface(child: mainContent) : mainContent,
    );
  }

  /// The editor of [filePath], once the project's Dart language server
  /// started, or couldn't, which takes a fraction of a second the first
  /// time; the editor uses that server for as long as it lives, so a new
  /// server makes a new editor.
  Widget _editorOf(WidgetRef ref, String filePath) =>
      switch (ref.watch(dartLanguageServerProvider)) {
        AsyncValue(isLoading: true) => const LoadingPlaceholder(),
        AsyncValue(:final value) => EditorScreen(
          key: ValueKey(value),
          filePath: filePath,
          languageServer: value,
          onClose: onClose,
        ),
      };
}
