import 'package:fide/panels/center/editor/code_forge_renderer.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the code editor [child] (a `CodeForge`) from showing its hover
/// card, closing it the moment it opens, before it is drawn.
///
/// CodeForge draws the card from the pointer's height down, over the very
/// line pointed at, and offers no way to place it elsewhere or turn it
/// off; the light bulb at the caret offers what to do with the name
/// there instead. The card opens through [CodeForgeRenderer.hoverOf].
class NoHoverCard extends StatefulWidget {
  /// Creates the guard of [child].
  const NoHoverCard({super.key, required this.child});

  /// The code editor guarded.
  final Widget child;

  @override
  State<NoHoverCard> createState() => _NoHoverCardState();
}

class _NoHoverCardState extends State<NoHoverCard> {
  /// The renderer's hover notifier closed by [_close]; null until found.
  ValueNotifier<Object?>? _hover;
  @override
  void initState() {
    super.initState();
    _guardAfterFrame();
  }

  @override
  void dispose() {
    _hover?.removeListener(_close);
    super.dispose();
  }

  @override
  void didUpdateWidget(NoHoverCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new editor (another theme) brings a new renderer
    _guardAfterFrame();
  }

  @override
  Widget build(BuildContext context) => widget.child;

  /// Closes the card as it opens: the renderer then draws none.
  void _close() {
    final hover = _hover;
    if (hover != null && hover.value != null) hover.value = null;
  }

  /// Guards the renderer's notifier once [NoHoverCard.child] is laid out.
  void _guardAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      if (!mounted) return;
      final hover = CodeForgeRenderer.hoverOf(context);
      if (hover == null || identical(hover, _hover)) return;
      _hover?.removeListener(_close);
      _hover = hover..addListener(_close);
    });
  }
}
