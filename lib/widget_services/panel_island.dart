import 'package:fide/constants/constants.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/widgets/panel_surface.dart';
import 'package:fide/widgets/window_rect_reporter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A rounded, borderless surface that floats a workspace panel above the
/// `AppTheme.workspaceBackground` gradient; the contrast with the gradient
/// alone separates the panels. An island whose content paints its own
/// [PanelSurface]s, such as a side panel or the project overview, is left
/// clear behind them.
///
/// A click or the focus inside makes its [panel] the
/// [activePanelProvider], which the gradient centers on: on the island
/// itself, which reports to [islandWindowRectProvider] wherever the layout
/// puts it.
///
/// The active island is outlined in the primary color, the outline fading
/// in and out as the focus moves ([AppDuration.activeOutline]), so the
/// panel the keyboard is in shows even while the gradient's glow sits
/// between two panels; an island whose [PanelSurface]s split it into
/// panes ([isOutlinedBySurfaces]) lets them trace it around each pane, so
/// it never crosses a gap.
///
/// Each island paints on its own layer, so a spinner, progress bar or
/// hover fade in one panel repaints that panel alone, not the editor
/// text and the other panels beside it.
class PanelIsland extends ConsumerWidget {
  /// Creates an island around [child], holding [panel] or, when null, the
  /// editor area.
  const PanelIsland({
    super.key,
    required this.child,
    this.panel,
    this.isClear = false,
    this.isOutlinedBySurfaces = false,
  });

  /// The panel content, clipped to the island's rounded corners.
  final Widget child;

  /// Whether [child] shows straight on the gradient, without the
  /// island's surface behind it.
  final bool isClear;

  /// Whether [child]'s [PanelSurface]s trace the active outline around
  /// their pieces, instead of the island around its edge; for a clear
  /// island whose surfaces leave gaps between panes.
  final bool isOutlinedBySurfaces;

  /// The side panel the island holds; null for the editor area.
  final SidePanel? panel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void activate() => ref.read(activePanelProvider.notifier).set(panel);
    final isActive = ref.watch(activePanelProvider) == panel;
    final primary = Theme.of(context).colorScheme.primary;
    // Focus only reports the focus moving into the content: it takes none
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused) activate();
      },
      child: Listener(
        onPointerDown: (_) => activate(),
        // Outside the island's layer, so it repaints, and measures, as the
        // panels around it move it
        child: WindowRectReporter(
          onMoved: (rect) =>
              ref.read(islandWindowRectProvider(panel).notifier).set(rect),
          child: TweenAnimationBuilder<Color?>(
            duration: AppDuration.activeOutline,
            tween: ColorTween(
              end: primary.withValues(alpha: isActive ? AppOpacity.muted : 0),
            ),
            child: _surface(context),
            builder: (_ /*context*/, outline, surface) => _outlined(
              outline ?? Colors.transparent,
              surface ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }

  /// [surface] outlined in [outline]: by its [PanelSurface]s when
  /// [isOutlinedBySurfaces], else around the island's edge, outside its
  /// layer, so the outline fading never repaints the panel's content.
  Widget _outlined(Color outline, Widget surface) => isOutlinedBySurfaces
      ? PanelSurfaceOutline(color: outline, child: surface)
      : DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: AppRadius.islandBox,
            border: Border.all(color: outline, width: AppBorderWidth.thin),
          ),
          child: surface,
        );

  /// The island's own layer: [child] clipped to its corners, on its
  /// surface unless [isClear].
  Widget _surface(BuildContext context) => RepaintBoundary(
    child: ClipRRect(
      borderRadius: AppRadius.islandBox,
      child: isClear
          ? child
          : ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: child,
            ),
    ),
  );
}
