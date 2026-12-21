import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// The rows of a section that may list many, such as its findings,
/// scrolling within [AppSize.sectionListMaxHeight] so the panel's other
/// content stays in view; as tall as its rows when they are few.
class SectionList extends StatelessWidget {
  /// Creates the list of [children].
  const SectionList(List<Widget> this.children, {super.key})
    : itemCount = null,
      itemBuilder = null,
      controller = null;

  /// Creates the list of [itemCount] rows built by [itemBuilder] as they
  /// scroll into view, for a list that may be long, such as a palette's
  /// results or a log; [controller] scrolls it.
  const SectionList.builder({
    super.key,
    required int this.itemCount,
    required IndexedWidgetBuilder this.itemBuilder,
    this.controller,
  }) : children = null;

  /// The rows, in order; null for [SectionList.builder].
  final List<Widget>? children;

  /// Scrolls the lazy list; none when null.
  final ScrollController? controller;

  /// Builds the row at an index; null for [children].
  final IndexedWidgetBuilder? itemBuilder;

  /// How many rows [itemBuilder] builds; null for [children].
  final int? itemCount;

  @override
  Widget build(BuildContext context) {
    final children = this.children;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxHeight: AppSize.sectionListMaxHeight,
      ),
      child: children != null
          ? ListView(shrinkWrap: true, children: children)
          : ListView.builder(
              controller: controller,
              shrinkWrap: true,
              itemCount: itemCount,
              itemBuilder: itemBuilder!,
            ),
    );
  }
}
