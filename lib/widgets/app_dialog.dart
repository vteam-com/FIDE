import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// Every dialog of the app: [title], [content] as wide as
/// [AppSize.dialogWidth] and [actions], Close or Cancel first, the action
/// last; a details view, a confirmation, a prompt and a blocking task look
/// alike.
class AppDialog extends StatelessWidget {
  /// Creates the dialog titled [title] showing [content].
  const AppDialog({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
    this.scrollable = true,
  });

  /// The buttons at the bottom, Close or Cancel first.
  final List<Widget> actions;

  /// What the dialog shows.
  final Widget content;

  /// Whether [content] scrolls in the dialog; false for content that
  /// sizes and scrolls itself, such as a lazy list.
  final bool scrollable;

  /// The heading.
  final Widget title;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: title,
      content: SizedBox(
        width: AppSize.dialogWidth(context),
        child: scrollable ? SingleChildScrollView(child: content) : content,
      ),
      actions: actions,
    );
  }
}
