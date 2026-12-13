import 'package:material_ui/material_ui.dart';

/// Marks content inside an `OutlinedSurface`, so a box drawn there knows
/// it sits in another and pads its content tighter, leaving the room to
/// what it shows: its parent's inset already parts it from the panel.
class SurfaceNesting extends InheritedWidget {
  /// Marks [child] as inside a box.
  const SurfaceNesting({super.key, required super.child});

  /// Whether [context] is inside a box.
  static bool isNested(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SurfaceNesting>() != null;

  @override
  bool updateShouldNotify(SurfaceNesting oldWidget) => false;
}
