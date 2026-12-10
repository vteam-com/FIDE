import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A strip above a panel's content, such as its tabs, toolbar or search
/// bar, or below it as a footer, separated from it by a thin divider.
class HeaderBar extends StatelessWidget {
  /// Creates the strip around [child], inset by the panels' content
  /// padding.
  const HeaderBar({super.key, required this.child, this.isFooter = false})
    : height = null,
      startInset = 0;

  /// Creates the strip atop a panel around [child], as tall as every
  /// panel's, so the side panels' tabs and the editor header line up.
  const HeaderBar.top({super.key, required this.child})
    : isFooter = false,
      height = AppSize.panelHeaderHeight,
      startInset = 0;

  /// Creates the toolbar atop a center view (the editor, Architecture)
  /// around [child]: as tall as [HeaderBar.top], inset at its start only,
  /// so its last button ends at the view's edge.
  const HeaderBar.toolbar({super.key, required this.child})
    : isFooter = false,
      height = AppSize.panelHeaderHeight,
      startInset = AppSpacing.medium;

  /// The header content.
  final Widget child;

  /// The strip's fixed height, or null to fit [child].
  final double? height;

  /// Whether the strip sits below the content, its divider on top.
  final bool isFooter;

  /// Room before [child] in a strip of fixed [height].
  final double startInset;

  @override
  Widget build(BuildContext context) {
    final divider = BorderSide(
      color: Theme.of(context).dividerColor,
      width: AppBorderWidth.thin,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: isFooter ? Border(top: divider) : Border(bottom: divider),
      ),
      child: height == null
          ? ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSize.panelHeaderHeight,
              ),
              child: Padding(
                padding: AppPadding.header,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: child,
                ),
              ),
            )
          : SizedBox(
              height: height,
              child: Padding(
                padding: EdgeInsetsDirectional.only(start: startInset),
                child: child,
              ),
            ),
    );
  }
}
