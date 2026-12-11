import 'dart:math' as math;

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widgets/panel_surface.dart';
import 'package:fide/widgets/resizable_splitter.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_pane_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'split_panes.layout.dart';
part 'split_panes.render.dart';

/// A side panel's [panes] stacked top to bottom, each an island of its
/// own: apart by the [ResizableSplitter] the editor and the terminal
/// share, a [PanelSurfaceGap] showing the workspace gradient, their
/// corners beside it rounded.
///
/// The panes use all the height: a pane folded to its header gives its
/// room to the open ones, which share the rest, as the user dragged the
/// splitters between them; an open pane with little to show takes its
/// height while another can use the room, else they all stretch, until
/// a drag sets the open panes' heights. Any splitter between two open
/// panes drags. The shares are kept by [id] in [splitWeightsProvider],
/// the folds in [splitFoldsProvider].
class SplitPanes extends ConsumerWidget {
  /// Creates the split [id] of [panes].
  const SplitPanes({super.key, required this.id, required this.panes});

  /// Names the split, so its shares are kept apart from other splits'.
  final String id;

  /// The panes, top to bottom.
  final List<SplitPane> panes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(splitWeightsProvider(id));
    final foldsProvider = splitFoldsProvider(id);
    final folds = ref.watch(foldsProvider);
    bool isOpen(SplitPane pane) => !pane.isSection || !folds.contains(pane.id);
    final last = panes.length - 1;
    return _SplitPanesLayout(
      opens: [for (final pane in panes) isOpen(pane)],
      weights: [for (final pane in panes) stored[pane.id]],
      children: [
        for (final (index, pane) in panes.indexed) ...[
          if (index > 0)
            PanelSurfaceGap(
              key: ValueKey(('gap', pane.id)),
              child: Builder(
                builder: (gapContext) => ResizableSplitter(
                  isHorizontal: true,
                  onResize: (delta) => _resize(ref, gapContext, index, delta),
                ),
              ),
            ),
          ClipRRect(
            key: ValueKey(pane.id),
            borderRadius: BorderRadius.vertical(
              top: index > 0 ? PanelSurface.corner : Radius.zero,
              bottom: index < last ? PanelSurface.corner : Radius.zero,
            ),
            child: pane.isSection
                ? SplitPaneScope(
                    isExpanded: isOpen(pane),
                    onToggle: () => ref
                        .read(foldsProvider.notifier)
                        .set(
                          isOpen(pane)
                              ? {...folds, pane.id}
                              : folds.difference({pane.id}),
                        ),
                    child: pane.child,
                  )
                : SplitPaneScope.nested(child: pane.child),
          ),
        ],
      ],
    );
  }

  /// Moves the splitter above pane [below] by [delta], between two open
  /// panes, and keeps the open panes' new shares.
  void _resize(
    WidgetRef ref,
    BuildContext gapContext,
    int below,
    double delta,
  ) {
    final layout = gapContext
        .findAncestorRenderObjectOfType<_RenderSplitPanes>();
    final shares = layout?.drag(below, delta);
    if (shares == null) return;
    final provider = splitWeightsProvider(id);
    ref.read(provider.notifier).set({
      ...ref.read(provider),
      for (final (index, share) in shares.indexed) panes[index].id: ?share,
    });
  }
}
