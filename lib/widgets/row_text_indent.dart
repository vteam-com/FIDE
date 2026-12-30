import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/row_outset.dart';
import 'package:material_ui/material_ui.dart';

/// Content under a row, such as why a finding has no fix or the files a
/// failed check names, indented to start under the row's text: past the
/// row's inset and its leading control, so every such note lines up.
class RowTextIndent extends StatelessWidget {
  /// Indents [child] under the text of the row above it.
  const RowTextIndent({super.key, required this.child});

  /// The content indented.
  final Widget child;

  /// Where a row's text starts: past its inset (`AppPadding.listItem`'s),
  /// a leading control as wide as [AppSize.compactControl] and the gap
  /// after it.
  static const double start =
      AppSpacing.medium + AppSize.compactControl + AppSpacing.tiny;

  @override
  Widget build(BuildContext context) => RowOutset(
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        start: start,
        end: AppSpacing.medium,
      ),
      child: child,
    ),
  );
}
