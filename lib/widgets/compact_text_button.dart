import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/icon_only_labels.dart';
import 'package:fide/widgets/optional_tooltip.dart';
import 'package:material_ui/material_ui.dart';

/// A small text button that fits inside a row of caption text, such as
/// "Edit" next to a file name or "Install" next to a missing tool; under
/// [IconOnlyLabels], one with an [icon] shows it alone, [label] as tooltip.
class CompactTextButton extends StatelessWidget {
  /// Creates the button labelled [label].
  const CompactTextButton({
    super.key,
    required String this.label,
    required this.onPressed,
    this.icon,
    this.tooltip,
  }) : content = null;

  /// Creates the button showing [content] rather than a label, such as
  /// the title bar's quality score with its badge, or what its debug
  /// toolbar targets.
  const CompactTextButton.content({
    super.key,
    required Widget this.content,
    required this.onPressed,
    this.tooltip,
  }) : label = null,
       icon = null;

  /// The look of every compact text button.
  static final ButtonStyle _style = TextButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tiny),
    minimumSize: const Size(
      AppSize.compactTextButtonMinWidth,
      AppSize.compactControl,
    ),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: AppTextStyle.caption,
  );

  /// What the button shows in place of [label]; none when null.
  final Widget? content;

  /// Glyph before [label]; none when null.
  final IconData? icon;

  /// The button text, unless it shows [content].
  final String? label;

  /// Called when pressed; the button is disabled when null.
  final VoidCallback? onPressed;

  /// Shown while the pointer is over the button; none when null.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final label = this.label ?? '';
    if (icon != null && IconOnlyLabels.of(context)) {
      return CompactIconButton(
        icon: icon,
        tooltip: tooltip ?? label,
        onPressed: onPressed,
        color: Theme.of(context).colorScheme.primary,
      );
    }
    final button = icon == null
        ? TextButton(
            onPressed: onPressed,
            style: _style,
            child: content ?? Text(label),
          )
        : TextButton.icon(
            onPressed: onPressed,
            style: _style,
            icon: Icon(icon, size: AppIconSize.small),
            label: Text(label),
          );
    return OptionalTooltip(message: tooltip, child: button);
  }
}
