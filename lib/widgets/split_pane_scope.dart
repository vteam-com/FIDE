import 'package:material_ui/material_ui.dart';

/// Tells the `SectionPanel` heading a `SplitPanes` pane that it is the
/// pane, whose fold the split owns: [isExpanded], flipped by [onToggle].
/// Sections nested in a pane's content sit under [SplitPaneScope.nested],
/// so they stay boxes.
class SplitPaneScope extends InheritedWidget {
  /// Marks [child] as the section heading a pane, open when [isExpanded].
  const SplitPaneScope({
    super.key,
    required this.isExpanded,
    required VoidCallback this.onToggle,
    required super.child,
  });

  /// Marks [child] as content of a pane, not the section heading it.
  const SplitPaneScope.nested({super.key, required super.child})
    : isExpanded = true,
      onToggle = null;

  /// Whether the pane is open.
  final bool isExpanded;

  /// Folds or opens the pane; null for content nested in a pane.
  final VoidCallback? onToggle;

  /// The scope of the pane the section at [context] heads; null when it
  /// heads none.
  static SplitPaneScope? paneAt(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SplitPaneScope>();
    return scope?.onToggle == null ? null : scope;
  }

  @override
  bool updateShouldNotify(SplitPaneScope oldWidget) =>
      isExpanded != oldWidget.isExpanded || onToggle != oldWidget.onToggle;
}
