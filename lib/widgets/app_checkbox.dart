import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// The app's checkbox, an [AppSize.compactControl] square fitting a row's
/// icon slot: the one `CheckListTile` shows, so every checkbox looks and
/// reads alike, a checkbox to screen readers.
class AppCheckbox extends StatelessWidget {
  /// Creates the box, checked when [value].
  const AppCheckbox({super.key, required this.value, required this.onChanged});

  /// The densest Material allows, shrinking the box's 40 px area to
  /// [AppSize.compactControl].
  static const VisualDensity _density = VisualDensity(
    horizontal: VisualDensity.minimumDensity,
    vertical: VisualDensity.minimumDensity,
  );

  /// Called with the new check state; the box is disabled when null.
  final ValueChanged<bool>? onChanged;

  /// Whether the box is checked.
  final bool value;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return SizedBox.square(
      dimension: AppSize.compactControl,
      child: Checkbox(
        value: value,
        visualDensity: _density,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onChanged: onChanged == null
            ? null
            : (checked) => onChanged(checked ?? false),
      ),
    );
  }
}
