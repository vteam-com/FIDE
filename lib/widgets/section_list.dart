import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// The rows of a section that may list many, such as its findings,
/// scrolling within [AppSize.sectionListMaxHeight] so the panel's other
/// content stays in view; as tall as its rows when they are few.
class SectionList extends StatelessWidget {
  /// Creates the list of [children].
  const SectionList(this.children, {super.key});

  /// The rows, in order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxHeight: AppSize.sectionListMaxHeight,
      ),
      child: ListView(shrinkWrap: true, children: children),
    );
  }
}
