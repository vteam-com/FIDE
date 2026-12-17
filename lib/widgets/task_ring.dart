import 'package:material_ui/material_ui.dart';

/// The mark of a task running behind its glyph: Material 3 Expressive's
/// loading indicator as one scalloped shape turning, never morphing,
/// behind a `TaskButton` and behind a side panel tab's icon while the
/// panel's work runs.
///
/// The shape fills the ring's slot in the theme's inverse primary color,
/// light behind the light theme's dark glyphs and dark behind the dark
/// theme's light ones, the glyph drawn over it in its own color, so a glyph
/// wider than the shape stays readable where it passes the shape's edge.
///
/// Its slot keeps the ring's [size] whether it spins or not, so nothing
/// moves when it shows.
class TaskRing extends StatelessWidget {
  /// Creates the ring around [child], spinning while [spinning].
  const TaskRing({
    super.key,
    required this.size,
    required this.spinning,
    required this.child,
  });

  /// The one shape the indicator shows: given twice, as it morphs between
  /// at least two, so it only turns; round enough to cover the glyph
  /// evenly, its scallops showing the turn.
  static final List<RoundedPolygon> _shape = [
    MaterialShapes.cookie9Sided,
    MaterialShapes.cookie9Sided,
  ];

  /// The share of a loading indicator's box its shape spans: Material's
  /// 38 dp shape in a 48 dp indicator. The indicator is laid out larger
  /// than the slot by its inverse, so its shape spans the slot.
  static const double _shapeShare = 38 / 48;

  /// The glyph the ring surrounds, centered in it.
  final Widget child;

  /// Width and height of the ring and of its slot.
  final double size;

  /// Whether the ring shows and spins.
  final bool spinning;

  @override
  Widget build(BuildContext context) {
    final box = size / _shapeShare;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (spinning)
            // It morphs on its own layer, so each frame repaints the shape
            // alone, not the row, panel or window around it
            RepaintBoundary(
              child: OverflowBox(
                maxWidth: box,
                maxHeight: box,
                child: LoadingIndicator(
                  color: Theme.of(context).colorScheme.inversePrimary,
                  polygons: _shape,
                  constraints: BoxConstraints.tight(Size.square(box)),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}
