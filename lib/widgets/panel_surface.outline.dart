part of 'panel_surface.dart';

/// The color the [PanelSurface]s below trace their outline in: the active
/// panel's accent, fading in and out as the focus moves; transparent when
/// the panel isn't active.
class PanelSurfaceOutline extends InheritedWidget {
  /// Gives [color] to the surfaces in [child].
  const PanelSurfaceOutline({
    super.key,
    required this.color,
    required super.child,
  });

  /// The outline's color.
  final Color color;

  /// The outline color the nearest [PanelSurfaceOutline] gives; transparent
  /// when there is none.
  static Color of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<PanelSurfaceOutline>()
          ?.color ??
      Colors.transparent;

  @override
  bool updateShouldNotify(PanelSurfaceOutline oldWidget) =>
      color != oldWidget.color;
}
