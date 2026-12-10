import 'package:fide/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// The syntax highlight styles of a code editor, built once per app theme:
/// CodeForge restarts its background highlighter whenever it receives a
/// new map, so building one on every frame would discard highlighting
/// before it ever completes.
class EditorCodeTheme {
  Map<String, TextStyle>? _styles;

  ThemeData? _source;

  /// The highlight styles of [theme], the same map while it is the same.
  Map<String, TextStyle> of(ThemeData theme) {
    final styles = _styles;
    if (styles != null && theme == _source) return styles;
    _source = theme;
    return _styles = AppTheme.codeTheme(theme);
  }
}
