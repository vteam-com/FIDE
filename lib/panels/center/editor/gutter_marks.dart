import 'package:code_forge/code_forge.dart';
import 'package:material_ui/material_ui.dart';

/// One kind of mark in an editor's gutter, such as its breakpoints or its
/// coverage: those shown are replaced together, once the frame is drawn.
class GutterMarks {
  /// Creates the marks [_code] shows.
  GutterMarks(this._code);

  final CodeForgeController _code;

  /// The ids of the marks shown.
  List<String> _shown = const [];

  /// What [showAfterFrame] was last asked to mark.
  Object? _asked;

  /// Calls [show] after this frame when [asked], all it draws the marks
  /// from, changed since the last call: CodeForge repaints as its marks
  /// change, which it can't while the editor builds; nothing once
  /// [isActive] says the editor is gone.
  void showAfterFrame(
    Object asked, {
    required bool Function() isActive,
    required VoidCallback show,
  }) {
    if (asked == _asked) return;
    _asked = asked;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isActive()) show();
    });
  }

  /// Shows [marks] in place of those shown.
  void replace(List<GutterDecoration> marks) {
    _shown.forEach(_code.removeGutterDecoration);
    _shown = [for (final mark in marks) mark.id];
    if (marks.isNotEmpty) _code.addGutterDecorations(marks);
  }
}
