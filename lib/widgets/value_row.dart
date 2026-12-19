import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:material_ui/material_ui.dart';

/// The row of a value read from the app: `name: value` in code style,
/// the value whole on hover, such as a variable of the paused app or a
/// widget's property.
class ValueRow extends StatelessWidget {
  /// Creates the row of [name] holding [value], with its [actions].
  const ValueRow({
    super.key,
    required this.name,
    required this.value,
    this.actions = const [],
  });

  /// Buttons acting on the value, at the row's end.
  final List<Widget> actions;

  /// What holds the value: a variable's, a field's or a property's name.
  final String name;

  /// What it holds, as the app writes it.
  final String value;

  @override
  Widget build(BuildContext context) => TreeRow(
    icon: TreeRow.blankIcon,
    name: '$name: $value',
    nameStyle: AppTextStyle.code,
    note: value,
    actions: actions,
  );
}
