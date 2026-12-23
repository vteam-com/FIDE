import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/svg_icon.dart';
import 'package:material_ui/material_ui.dart';

/// A small, unpadded icon button for toolbars and panel headers; a
/// [selected] one, such as a toggle that is on, shows in the primary color,
/// and one given a [fill] is a filled circle, its glyph in
/// [AppTheme.onFill], for an action that must stand out, such as the title
/// bar's Play or a task's Stop.
class CompactIconButton extends StatelessWidget {
  /// Creates a button showing [icon] that calls [onPressed].
  const CompactIconButton({
    super.key,
    required IconData this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.fill,
    this.selected = false,
  }) : svgAsset = null,
       iconSize = AppIconSize.medium,
       size = AppSize.compactControl;

  /// Creates a button for the strip atop a panel, its icon as large as
  /// the side panels' tab icons and as tall as the strip.
  const CompactIconButton.header({
    super.key,
    required IconData this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.selected = false,
  }) : svgAsset = null,
       fill = null,
       iconSize = AppIconSize.panelHeader,
       size = AppSize.panelHeaderHeight;

  /// Creates the Close button of a dialog, a bar, a view or a pane, its
  /// glyph [AppIcon.close], [tooltip] naming the shortcut when one closes
  /// it too.
  const CompactIconButton.close({
    super.key,
    required this.onPressed,
    this.tooltip = AppStrings.close,
  }) : icon = AppIcon.close,
       svgAsset = null,
       color = null,
       fill = null,
       selected = false,
       iconSize = AppIconSize.medium,
       size = AppSize.compactControl;

  /// Creates a button showing the SVG icon [svgAsset].
  const CompactIconButton.svg({
    super.key,
    required String this.svgAsset,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
  }) : icon = null,
       color = null,
       fill = null,
       iconSize = AppIconSize.medium,
       size = AppSize.compactControl;

  /// The button as drawn, on every platform: no touch target padding
  /// around it.
  static const ButtonStyle _shrinkWrapped = ButtonStyle(
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  /// Icon color; the theme's when null.
  final Color? color;

  /// The circle's fill, the glyph drawn over it in [AppTheme.onFill]; a
  /// plain glyph when null.
  final Color? fill;

  /// The glyph shown, unless [svgAsset] is.
  final IconData? icon;

  /// The glyph's size.
  final double iconSize;

  /// Called on tap; the button is disabled when null.
  final VoidCallback? onPressed;

  /// Whether the button shows as on, in the primary color.
  final bool selected;

  /// The button's least width and height.
  final double size;

  /// The SVG glyph shown in place of [icon].
  final String? svgAsset;

  /// Hover text naming the action.
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final svgAsset = this.svgAsset;
    final fill = this.fill;
    // Both take the same arguments; filled, a disabled one keeps its circle
    return (fill == null ? IconButton.new : IconButton.filled)(
      onPressed: onPressed,
      icon: svgAsset == null ? Icon(icon) : SvgIcon(svgAsset),
      iconSize: iconSize,
      color: selected ? Theme.of(context).colorScheme.primary : color,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      // As drawn, on every platform: no touch target padding around it
      style: fill == null
          ? _shrinkWrapped
          : IconButton.styleFrom(
              backgroundColor: fill,
              foregroundColor: AppTheme.onFill(fill),
            ).merge(_shrinkWrapped),
    );
  }
}
