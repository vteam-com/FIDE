import 'package:fide/constants/constants.dart';
import 'package:fide/models/outline_kind.dart';
import 'package:fide/widgets/outline_kind_style.dart';
import 'package:material_ui/material_ui.dart';

/// The icon of an [OutlineKind], in its color: a symbol in a file's
/// outline and in the code editor's completions alike.
class OutlineKindIcon extends StatelessWidget {
  /// Creates the icon of [kind].
  const OutlineKindIcon(this.kind, {super.key});

  /// The kind of symbol shown.
  final OutlineKind kind;

  @override
  Widget build(BuildContext context) {
    return Icon(
      kind.icon,
      color: kind.colorIn(Theme.of(context).colorScheme),
      size: AppIconSize.medium,
    );
  }
}
