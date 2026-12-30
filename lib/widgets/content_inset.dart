import 'package:material_ui/material_ui.dart';

/// Tells the content below it whether it is inset from the edges of the
/// box or panel around it, by at least a row's own inset
/// (`AppPadding.listItem`): a row there lines up with the text beside it,
/// its fill reaching into that inset (`RowOutset`), while one filling its
/// panel edge to edge, as the Explorer's, keeps its own inset.
///
/// Whatever pads content marks it: `SectionPanel`, `OutlinedSurface`,
/// `PanelScrollView` and `AppDialog`.
class ContentInset extends InheritedWidget {
  /// Marks [child] as inset, or as filling its box when not [isInset].
  const ContentInset({super.key, this.isInset = true, required super.child});

  /// Whether the content is inset.
  final bool isInset;

  /// Whether the content at [context] is inset: false outside any box.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ContentInset>()?.isInset ??
      false;

  @override
  bool updateShouldNotify(ContentInset oldWidget) =>
      isInset != oldWidget.isInset;
}
