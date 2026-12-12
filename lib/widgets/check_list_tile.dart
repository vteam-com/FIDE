import 'package:fide/widgets/app_checkbox.dart';
import 'package:material_ui/material_ui.dart';

/// A dense row with its checkbox first, answering a yes/no question, such
/// as a language to support; a list's entries are `TreeRow`-based rows,
/// an [AppCheckbox] as their icon when they can be picked.
///
/// The one checkbox row of the app.
class CheckListTile extends StatelessWidget {
  /// Creates the row for [title], checked when [value].
  const CheckListTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.trailing,
  });

  /// Called with the new check state; the row is disabled when null.
  final ValueChanged<bool>? onChanged;

  /// Shown under [title]; none when null.
  final Widget? subtitle;

  /// The row's main text.
  final Widget title;

  /// Shown at the end of the row, such as a button; none when null.
  final Widget? trailing;

  /// Whether the box is checked.
  final bool value;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: ListTile(
        dense: true,
        enabled: onChanged != null,
        leading: AppCheckbox(value: value, onChanged: onChanged),
        title: title,
        subtitle: subtitle,
        trailing: trailing,
        onTap: onChanged == null ? null : () => onChanged(!value),
      ),
    );
  }
}
