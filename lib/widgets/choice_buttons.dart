import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// A compact row of joined buttons picking one of [values], each shown by
/// its [icon] with its [label] as a tooltip, small enough for a toolbar:
/// the picked one filled in the primary color (`AppTheme`'s segmented
/// button theme); given [isAvailable], the others tell whether each is
/// available: its glyph in the success green when it is, dimmed when not.
class ChoiceButtons<T> extends StatelessWidget {
  /// Creates the buttons for [values], [selected] highlighted.
  const ChoiceButtons({
    super.key,
    required this.values,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onSelected,
    this.isAvailable,
  });

  /// Glyph of a value, such as an `Icon`, tinted by the button.
  final Widget Function(T value) icon;

  /// Whether a value is available, such as a platform the project
  /// configures; an unavailable one is still picked as the others. Every
  /// glyph is neutral when null.
  final bool Function(T value)? isAvailable;

  /// Name of a value, shown as its tooltip.
  final String Function(T value) label;

  /// Called with the value picked.
  final ValueChanged<T> onSelected;

  /// The value highlighted.
  final T selected;

  /// The choices, in display order.
  final List<T> values;
  @override
  Widget build(BuildContext context) {
    return SegmentedButton<T>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: AppPadding.chipLabel,
        minimumSize: const Size(0, AppSize.compactControl),
        textStyle: AppTextStyle.caption,
        iconSize: AppIconSize.medium,
      ),
      segments: [
        for (final value in values)
          ButtonSegment(
            value: value,
            icon: _glyph(context, value),
            tooltip: label(value),
          ),
      ],
      selected: {selected},
      onSelectionChanged: (selection) => onSelected(selection.first),
    );
  }

  /// The color of a glyph telling whether what it stands for
  /// [isAvailable], such as a platform the project configures, wherever
  /// it is told: the success green when it is, `onSurfaceVariant` when
  /// not.
  static Color availabilityColor(
    ColorScheme colorScheme, {
    required bool isAvailable,
  }) => isAvailable
      ? StatusTone.success.readableIn(colorScheme)
      : colorScheme.onSurfaceVariant;

  /// [icon] of [value]; when not picked and [isAvailable] is given, in
  /// the success green if available, in `onSurfaceVariant` if not.
  Widget _glyph(BuildContext context, T value) {
    final glyph = icon(value);
    final isAvailable = this.isAvailable;
    if (value == selected || isAvailable == null) return glyph;
    return IconTheme.merge(
      data: IconThemeData(
        color: availabilityColor(
          Theme.of(context).colorScheme,
          isAvailable: isAvailable(value),
        ),
      ),
      child: glyph,
    );
  }
}
