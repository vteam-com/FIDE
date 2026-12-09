import 'dart:math' as math;

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widgets/panel_surface.dart';
import 'package:fide/widgets/resizable_splitter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Two panes of a side panel stacked one above the other, apart by the
/// [ResizableSplitter] the editor and the terminal share, so the user
/// drags the height between them; the splitter is a [PanelSurfaceGap],
/// showing the workspace gradient between the panes as between two
/// islands, their corners beside it rounded; each pane keeps at least
/// [AppSize.splitPaneMinHeight], and the split, kept by [id] in
/// [splitTopShareProvider], stays where the user left it.
class VerticalSplit extends ConsumerWidget {
  /// Creates the split of [top] above [bottom], remembered as [id].
  const VerticalSplit({
    super.key,
    required this.id,
    required this.top,
    required this.bottom,
  });

  /// The top pane's corners beside the splitter, as the islands'.
  static const BorderRadius _topCorners = BorderRadius.vertical(
    bottom: PanelSurface.corner,
  );

  /// The bottom pane's corners beside the splitter, as the islands'.
  static const BorderRadius _bottomCorners = BorderRadius.vertical(
    top: PanelSurface.corner,
  );

  /// Panes the split shares its height between.
  static const int _paneCount = 2;

  /// The pane below the splitter.
  final Widget bottom;

  /// Names the split, so its height is kept apart from other splits'.
  final String id;

  /// The pane above the splitter.
  final Widget top;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final share = splitTopShareProvider(id);
    return LayoutBuilder(
      builder: (_ /*context*/, constraints) {
        final free = math.max(
          0.0,
          constraints.maxHeight - AppSize.splitterThickness,
        );
        final topHeight = _fit(ref.watch(share) * free, free);
        return Column(
          children: [
            SizedBox(
              height: topHeight,
              child: ClipRRect(borderRadius: _topCorners, child: top),
            ),
            PanelSurfaceGap(
              child: ResizableSplitter(
                isHorizontal: true,
                onResize: (delta) {
                  if (free == 0) return;
                  // Read again: several drags can arrive before a rebuild
                  final from = _fit(ref.read(share) * free, free);
                  ref.read(share.notifier).state =
                      _fit(from + delta, free) / free;
                },
              ),
            ),
            Expanded(
              child: ClipRRect(borderRadius: _bottomCorners, child: bottom),
            ),
          ],
        );
      },
    );
  }

  /// The top pane's [height] within the [free] height, leaving each pane
  /// [AppSize.splitPaneMinHeight], or an even share of [free] when it is shorter.
  static double _fit(double height, double free) {
    final least = math.min(AppSize.splitPaneMinHeight, free / _paneCount);
    return height.clamp(least, free - least);
  }
}
